# Flutter ↔ React Native parity

Goal: every screen and feature of the React Native app (`../sadaqa`) exists in this Flutter app and behaves the same.
Status after v1.1.0 (2026-12-04): ✅ done · 🟡 differs (noted)

| Area | RN | Flutter | Status |
|---|---|---|---|
| Home | `(tabs)/index.tsx` | `screens/home.dart` | ✅ next prayer + countdown, log prayers, goals ring, season banner, Ramadan card, ayah & nasiha of the day (share as image), challenges card, shortcuts |
| Quran tab, mushaf, tafsir, search, bookmarks, khatma | `quran.tsx`, `mushaf.tsx`, `tafsir/*`, `quran-search.tsx`, `khatma.tsx` | `quran.dart`, `mushaf.dart`, `quran_extra.dart` | ✅ ayah sheet (tafsir ×6, audio, bookmark, copy, image/text share), tafsir mode, font size, play surah with default reciter |
| Reciters, radio, mini player, background audio | `listen/*`, `radio.tsx`, `MiniPlayer` | `listen.dart`, `services/player.dart` | ✅ |
| Hifz (repeat, hide text, record yourself) | `hifz/*` | `hifz.dart` | ✅ |
| Adhkar, Hisn al-Muslim, favourites, search, tasbih | `(tabs)/azkar.tsx`, `azkar/*`, `hisn/*`, `azkar-*`, `tasbih.tsx` | `azkar.dart`, `hisn.dart`, `tasbih.dart` | ✅ |
| Sadaqa Jariya (my list + shared «ادع للجميع») | `(tabs)/deceased.tsx`, `deceased/[id].tsx` | `deceased.dart` | ✅ publish/approval status, server prayer counts, report |
| Encyclopedia, prayer guide, nasiha, names, quiz | `learn/*`, `prayer-guide/*`, `nasiha/*`, `names.tsx`, `quiz/*` | `learn.dart`, `prayer_guide.dart`, `misc.dart`, `quiz.dart` | ✅ 🟡 prayer postures are animated icons, not the RN SVG figure |
| Hadith books + hadith check | `hadith/*`, `hadith-check.tsx` | `hadith.dart` | ✅ (no image share for weak/fabricated) |
| Podcasts, lessons, YouTube | `podcasts/*`, `lessons/*`, `watch.tsx` | `podcasts.dart`, `watch.dart` | ✅ |
| Seasons, calendar, Ramadan, challenges, journey + badges | `seasons/*`, `calendar.tsx`, `ramadan.tsx`, `challenges/*`, `journey.tsx` | `seasons.dart`, `challenges.dart` | ✅ |
| Zakat, qibla | `zakat.tsx`, `qibla.tsx` | `quran_extra.dart`, `misc.dart` | ✅ live compass |
| Settings + all notifications | `settings.tsx`, `notifications.ts` | `settings.dart`, `services/notify.dart` | ✅ sticky adhan + «صلّيت» (works with app closed), nudges, spoken adhkar, salawat, seasons/challenges/streak, exact alarms |
| Islamic library (new) | `library/*` | `library.dart` | ✅ 4,084 OpenITI books |
| Share as image (new) | `ShareCard.tsx` | `widgets/share_card.dart` | ✅ 4 looks, post/story, save, app link |
| Intro, crash reports | `Intro.tsx`, `crash.ts` | `widgets/intro.dart`, `services/crash.dart` | ✅ |
| Offline downloads screen | `offline.tsx` | — | 🟡 not ported: Flutter caches tafsir/hadith/books as they are read |

## New in v1.20.0 (Flutter only)

| Area | Flutter | Notes |
|---|---|---|
| Universal search «البحث الشامل» | `screens/search.dart`, `util/search_match.dart` | One search (home tile, `/search`, `/azkar-search`, adhkar tab, More) over app sections, the whole Quran (6,236 ayat → Mushaf page), every dhikr/du'a, sunnah & seasons, the encyclopedia (title, summary and full text, with a snippet), the glossary, Names of Allah, advice, lesson channels and reciters — offline, indexed in the background; plus hadith, books and podcasts from the server (debounced, ≥3 letters, each fails quietly). One sideways chip row with counts; «الكل» shows the top results per group with «عرض الكل». Recent searches kept. |
| Glossary «معجم المصطلحات الشرعية» | `screens/glossary.dart`, `assets/data/glossary.json` | 330 terms in 8 fields (aqeedah, ibadat, mu'amalat, usul, hadith sciences, Quran sciences & tajweed, seerah, akhlaq) |
| Saved items «المحفوظات» | `screens/saved.dart` | Quran bookmarks, Hisn favourites, du'a favourites, saved topics, advice, books, favourite reciters, followed podcasts |
| Date converter «محوّل التاريخ» | `screens/tools.dart` | Hijri ↔ Gregorian (Umm al-Qura + the Hijri offset from settings), weekday, distance from today, occasion |
| Qada & fidya «قضاء الفوائت» | `screens/tools.dart` | Owed fasts and prayers counters (on the phone), fidya calculator |
| About & sources «عن التطبيق والمصادر» | `screens/about.dart` | Free for the sake of Allah (no ads, subscriptions, donations or payments), privacy notes, every data source with its licence where known, open-source licences page |
| Data | `daily_ayat.json`, `hijri.json` | Verse of the day: 54 → 267 (all checked against `quran.json`); 8 more calendar occasions |

## New in v1.21.0 (Flutter only)

| Area | Flutter | Server endpoint | Notes |
|---|---|---|---|
| Today's hadith on home | `screens/home.dart`, `screens/hadith_reader.dart` (`dailyHadith`) | `GET /api/hadith/daily?date=` | Same hadith for everyone per local date, kept on the phone for a week (offline); 6 lines, book · number, grade; tap opens the reader there. Falls back to the built-in pool when never loaded. Image sharing only for graded, accepted hadiths. |
| Hadith books reader «كتب الحديث» | `screens/hadith.dart` (`HadithBooksScreen`), `screens/hadith_reader.dart` | `GET /api/hadith/books`, `/api/hadith/book/:id?offset=&limit=`, `/api/hadith/:book/:number` | 12 books with counts (Musnad Ahmad, ad-Darimi marked ungraded); endless scroll, «الأحاديث السابقة», jump to a number (interpolates over skipped numbers), «تابع القراءة», save to «المحفوظات», search in this book; the old chapter-by-chapter reader stays behind the «الأبواب» button. |
| Hadith search filters | `screens/hadith.dart` (`HadithCheckScreen`) | `GET /api/hadith/search?book=&accepted=1` | Book dropdown, «الصحيح والحسن فقط», 50 results with a capped/total note, «في الكتاب» opens the reader. Server ignores `offset`, so no paging. |
| Search inside a library book | `screens/library.dart` (`BookSearchScreen`, `ReaderScreen(find:)`) | `GET /api/books/:id/search?q=` | Headings/snippets with the words marked; the reader opens the part, scrolls to the paragraph and marks the words. OpenITI credit shown. |
| Shared names sort | `screens/deceased.dart` | `GET /api/deceased?sort=new|prayers|random` | «الأحدث / الأكثر دعاءً / عشوائي» chips; «أسماء أخرى» for random. |
| Podcasts | `screens/podcasts.dart` | — | Search inside a section and a lazily built grid (القرآن والتجويد has ~360); followed podcasts the server no longer has (404) drop out quietly. |
| Data | `glossary.json` | — | 342 terms (+12 on hadith books and Quran riwayat/recitation). |

## New in v1.62.0 (app and web): 211 reciters for the ayah video with a search, the prophets' and Companions' stories told aloud, listening offline in the app

- **Reciters for «مقطع من القرآن».** 178 more Hafs reciters from mp3quran.net beside EveryAyah's 33 (`assets/data/clip_reciters.json`, web `public/data/clip_reciters.json`: id, name, kind, folder, surahs). mp3quran has whole-surah files and each ayah's start and end (`/api/v3/ayat_timing`); the files are CBR MP3, so an ayah is cut from its surah file by byte range, on whole frames (`lib/services/ayah_audio.dart`, web `src/ayahAudio.ts`): ID3 and the Info frame skipped, VBR files and files whose length does not fit the timings refused with an Arabic reason. Only the bytes of the chosen ayat are fetched. Reciters whose surah list lacks a chosen surah are hidden, with a line saying how many. Left out: other riwayat (they number and word ayat differently), «المصحف المعلم», 20 VBR recordings, and the ones EveryAyah already has. The cuts match EveryAyah's own files for the same recordings to within 20 ms.
- **The reciter list** (`ReciterPicker`, web `ReciterList`) has a search over names and kinds («مرتل», «مجوّد»…), «الأشهر» first and «كل القرّاء» after. The credit under the video names mp3quran.net for its reciters.
- **«استمع إلى القصة»** (`lib/services/story_audio.dart` + `lib/widgets/story_listen.dart`; web `src/stories/storyAudio.ts` + `StoryListen.tsx`): on a prophet's or a Companion's story, the episodes that tell it, from series already under «البودكاست»: «قصص الأنبياء» (narrated by د. علي بشير أحمد, the Qur'an by الشيخ أنس العمادي; «حكاية مسموعة») and الشيخ عثمان الخميس's lessons; for the Companions, «أسوياء» (مصطفى حسني) and المهندس علاء حامد. Matched by whole words in the titles (harun goes with musa; none for the Prophet ﷺ, who has «السيرة»). A series' episodes play in order, one after another. 24 prophets and 24 of the 32 Companions have at least one. Human voices only, no TTS.
- **Listening offline (app; the site's phone build had it).** `Downloads` (`lib/services/downloads.dart`): a download button by every surah on a reciter's page, every audio episode and every story episode; «تحميل كل السور» on a reciter's page, one at a time, after a word on the space it takes; the player plays the saved file (`AudioSource.file`) whenever there is one; «التنزيلات» (/downloads, in «المزيد» beside «الإذاعات», on «الاستماع» and in search) lists them with their sizes, plays them all, and removes one or all. Files are kept out of the phone's backups: Android's no_backup folder, iPhone `isExcludedFromBackup` (`noBackup` on the `sadaqa/adhan` channel). A cut-off or failed download leaves nothing behind; live radio is never saved.
- **Tests.** `test/ayah_audio_test.dart`, `test/downloads_test.dart` (6), `test/story_audio_test.dart` (4); `test_driver/video_check.dart` gains two videos with mp3quran reciters.

## v1.62.3 (app and web): more, round by round

- «تحدَّ أصدقاءك» after a quiz round shares the score with a link that opens the same quiz on the website (`/quiz/play?topic=…`), so a friend can play it without the app (`quizChallengeText` in both; the app had no share there before). `test/quiz_challenge_test.dart`.
- «اسأل صديقًا» under «سؤال اليوم» once answered: the question and its four choices (no answer) with a link `/quiz?q=id`; the site shows that question on top as «سؤال أرسله لك صديق», and after it «اسأل صديقًا آخر» (`quizAskText`, `quizById`). The app's «سؤال اليوم» now counts days as the site does (from 1970 by the device's date): on 17 December 2026 the app asked quran-38 and the site quran-53; now both ask the same. Same test file.
- «أيقونات حقيقية»: the feature tiles and the home shortcuts show the thing itself, drawn in two tones, instead of a generic symbol: a mosque, the Kaaba, the mushaf on its stand, prayer beads, a minaret, a prayer rug, a lantern, dates, a ewer, a palm, a water well, a house, a ship, books, scales, a calendar with a crescent and 15 more (31 shapes). One source, `tool/feature_glyphs.mjs`, writes both `lib/widgets/feature_glyph_data.dart` and the site's `src/components/featureGlyphData.ts`. The main features get their shape by name (`LABEL_GLYPHS`, the same names on both, tashkeel ignored); other tiles by their icon, and a tile with neither keeps its icon (`glyphFor`). Drawn by `FeatureGlyph` (the app reads the SVG paths itself, arcs included; the site uses react-native-svg). `test/feature_glyph_test.dart`.
- The welcome is new, «فجر الغرس» (2.6 s, a tap skips it): a night sky with twinkling stars (the same 34 on both) and a crescent turns to dawn behind a mosque on the horizon, while the mark plants itself from its own paths: the clay soil, the stem growing, the leaves and the bud opening, then the arch rising round it, a ring of light and slow rays; then «غَرْس», «ازرع اليوم ما تحصده غدًا» and ﴿وَمَا تُقَدِّمُوا لِأَنفُسِكُم مِّنْ خَيْرٍ تَجِدُوهُ عِندَ اللَّهِ﴾ with its place (البقرة: ١١٠). Reduced motion shows the finished scene briefly. App `IntroOverlay`, web `Intro`. Same test file.
- «خلفيات إيمانية» (in «غَرْسك»; route `/wallpapers`): a phone wallpaper with a verse or a dhikr, on one of four scenes (فجر with a mosque on the horizon, ليل with a crescent, ورقي under the mark's arch, زيتوني between two palms). 27 verses by [surah, ayah] with their text from the Mushaf data, 13 adhkar and duas copied from the app's own data with their sources, in `assets/data/wallpapers.json` = `src/data/wallpapers.json`. The words sit a little below the middle so the lock screen's clock stays clear; the size follows the length. Saved at 1080 × 2340: the app to the photos or the share sheet, the site downloads it (the site draws it on a canvas, so the preview is the saved picture).
- «وصيتي وحقوقي» (in «غَرْسك»; route `/wasiyya`): four tabs. «الوصية» is a free text with six prompts to tap (debts, what is owed to you, trusts, a bequest within a third to a non-heir, who carries it out, advice to the family) and a «last changed» date; a typed will not saved is kept on leaving. «ديون عليّ», «ديون لي» and «أمانات» each list who and what, marked paid, received or returned (and, for what is owed to you, «سامحته»), with «تراجع» and delete. Each tab shows its hadiths or verse with the source, copied from the reference articles (`wasiyya.json` in both, checked against learn.json), and links to the article on wills or trusts. «مشاركة كنص» sends the will and everything still open (the site shares it without the app link). It stays on the device.
- «القبلة بالشمس» (a card on the Qibla screen, `/qibla`; search «الشمس» or «تعامد»): today's moments when the sun, above the horizon (3° to 80°), is in the qibla direction (face it, shadow behind you) or right behind it (your shadow points to the qibla); passed ones are dimmed with «مضى», and when none is left today the next day is given («التالي» / «أقرب يوم»). Below it «تعامد الشمس على الكعبة»: the next two times the sun stands above the Kaaba (27/28 May 12:18 and 15/16 July 12:27, Makkah time), in local time, saying whether the sun is above your horizon then. NOAA solar equations, times rounded to the minute, the same maths in `services/sun_qibla.dart` and `src/sunQibla.ts` (checked on the same places). Worked out once per place, not on every compass tick.
- «رفيق السفر» (in «غَرْسك»; route `/safar`): pick a destination (Open-Meteo city search, as for the prayer city) and see the straight-line distance from the prayer city with what it says about the distance of shortening (about 80 km for most jurists; the road is what counts), and the qibla there. Then the verse and hadith on shortening, the five prayers with their rak'as (٤ ركعات ← ركعتان for the three that are shortened), joining and shortening as the article puts them with its notes on the schools, a five-item checklist before leaving (ticked items kept, «ابدأ من جديد لسفر آخر», a link to «وصيتي وحقوقي»), the farewell du'a, the travel du'a with a share button, what to do during the trip, and links to the three articles. Every ruling and du'a is copied word for word from learn.json into `safar.json` (the same file in both, checked).
- «يومي مع الصلاة» (in «غَرْسك»; route `/my-day`): the day as six spans between the prayers (بعد الفجر، الضحى، بعد الظهر، بعد العصر، بعد المغرب، بعد العشاء), each with its times for the prayer city and the span of now marked «الآن» (soft olive badge). Type a task and pick its span (the current one by default), or tap a suggestion of the span (أذكار الصباح، ورد القرآن، صلاة الضحى، راتبة الظهر، أذكار المساء، راتبة المغرب، الوتر، أذكار النوم، سورة الملك); tick, untick, delete. The day starts at Fajr, so the night after Isha belongs to the day before. «بقي من أمس ما لم يتم» moves yesterday's undone tasks to today in the same spans. Kept on the device under `myDay`, the last seven days.
- «صلاة الجنازة» (after «دليل الصلاة»; route `/janazah`): the funeral prayer to follow step by step, six steps (قبل التكبير، التكبيرات الأربع، التسليم) with four takbira dots, the du'a for the deceased (رواه مسلم) and the feminine/children note on the third, the short du'a on the fourth, «السابق/التالي» and «أعد» at the end. Then the madhhab note, the rulings and «اقرأ المقال كاملًا»; «سجلّي» counts funerals prayed and burials attended (Store/localStorage `janazah`, never below zero); «من الاحتضار إلى ما بعد الدفن» links the eight janaiz articles; «ادعُ لمن فقدت» opens the deceased list. All texts come word for word from learn.json via `janazah.json` (same file in both repos).
- «مولودي» (in «غَرْسك»; route `/mawlud`): optional name, ولد/بنت, birth date (app date picker, site day/month/year fields; not after today nor more than three years back). Shows the seventh day (the day of birth counts as the first), the fourteenth and twenty-first as weekday, Gregorian and Hijri (with the settings Hijri shift) and «اليوم/غدًا/بعد N/مضى»; the TIMES rulings; «مشاركة موعد العقيقة». «مقدارها» shows the hadith with «عن الولد: شاتان مكافئتان» or «عن البنت: شاة», the note and the Maliki view; the four newborn sunan to tick («X من ٤»); the opening hadith, intro and distribution; «ابدأ لمولود آخر». Kept under `mawlud`. All texts word for word from learn.json `udhiya-aqiqa` via `mawlud.json` (same file in both repos).
- «سجود السهو» (after «صلاة الجنازة»; route `/sahw`): «ماذا حدث في صلاتك؟» with five choices (زدت، نسيت التشهد الأول أو تركت شيئًا، سلّمت قبل التمام، شككت كم ركعة، سهوت خلف الإمام); a tap shows that case's rulings (the doubt case with its hadith, رواه مسلم, and the three steps), a second tap closes it. Then «كيف أسجد؟», «قبل السلام أم بعده؟» (the four schools), the opening hadith and intro, and «اقرأ المقال كاملًا». All texts word for word from learn.json `salah-sahw` via `sahw.json` (same file in both repos).
- «رفيق المريض» (in «غَرْسك» after «مولودي»; route `/sick`): two parts on a chip bar. «أزور مريضًا»: the خُرفة الجنة hadith and intro; «ما تقوله للمريض», the three du'as with sources, each with «أرسله لمريض» (share), and seven dots with «قلتها (N من ٧)» for the one said seven times; «آداب العيادة», the five rights hadith, the article link. «أنا مريض»: intro, التغابن ١٦ and the standing hadith; «كيف أصلي؟ اختر ما تستطيعه» (قائمًا، جالسًا، على جنبي، مستلقيًا) shows those steps, the chair paragraph for standing and sitting, and the Hanafi note; «الطهارة والجمع», الحج ٧٨, the article link; «ما يُستحب للمريض» with «وصيتي وحقوقي». Nothing is stored. All texts word for word from learn.json `salah-sick` and `janaiz-visiting-sick` via `sick.json` (same file in both repos).
- «أضحيتي» (in the More list after «دليل العمرة والحج»; route `/udhiya`): a hero with «الأيام حتى العيد» and five parts on a chip bar. «مواعيدها»: this year's dates on the Umm al-Qura calendar with the settings shift (the year turns after 13 Dhu al-Hijjah): the evening holding back starts, then 10 to 13 Dhu al-Hijjah with «اليوم/غدًا/بعد N/مضى», the end-of-time note, and the holding-back hadith, rules, ruling, mistake and wisdom. «شروطها»: pick ضأن، ماعز، بقر أو جاموس، إبل to see that age and sharing line; for a cow or camel, the price field and 1 to 7 partners give «نصيب كل شريك»; then the kinds, defects and sharing hadith. «الذبح»: time and manners. «التوزيع»: an optional weight splits into thirds («N كجم» on each), then what is not allowed, storing and agents. «حكمها»: the ruling, issues, the sacrifice for the dead and the ask-a-scholar note. Each part links its article. Kind, price, partners and weight stay on the device (`udhiya`); numbers accept Arabic or Latin digits. All texts word for word from learn.json `udhiya-*` via `udhiya.json` (same file in both repos). The app's `daysBetween` now rounds like the site's, so a span over the spring clock change no longer loses a day.
- «رأيت رؤيا» (in the More list after «سنن النوم»; route `/ruya`): a chip bar «حلم أكرهه» (first) / «رؤيا حسنة»; the steps for that case to tick off with «N من M» (a step that says «ثلاثًا» takes three taps, with three dots; a done step taps back to undone; switching case clears the ticks; «أتممت الخطوات» when all are done); the hadith for that case (the bad-dream story under it); then «أنواع ما يراه النائم», «ضوابط تعبير الرؤى», «تنبيهات» with the doctor note, and buttons to «سنن النوم» and the article. Nothing is stored. All texts word for word from learn.json `g4-ruqya-ruya` via `ruya.json` (same file in both repos).
- Calendar days over the clock changes: the app counts them with `daysBetween`/`dayOfYear` in `lib/util/days.dart` (on the UTC calendar; `seasons.dart` re-exports `daysBetween`) instead of `.inDays` on local times, which lost a day over the spring change. Fixed with it: streaks in «التحديات» and the prayer tracker no longer break that night; «الجمعة القادمة بعد…», the fasting days, the khatma plan and «أدعيتي»'s day counts; today's pick on the home cards, the daily question, deeds, kids' du'a and misc; and the ids of prayer alerts, anniversary and undated-name reminders (30 April and 1 May 2027 had the same day number, so one day's alert could replace the other's). The site already rounded almost everywhere; its notification day-of-year (two copies), the khatma plan day and the salawat week now count calendar days too. Elapsed counts (a podcast's age, days since a hifz review) stay as they are. `test/days_test.dart`.
- «فاتتني ركعة» `/masbuq` (`MasbuqScreen` / `app/masbuq.tsx`), in «المزيد» after «سجود السهو» and in search («مسبوق», «فاتتني ركعة»…): pick the prayer and how many rak'ahs were caught with the imam to see the article's worked example for that case and a row of the rak'ahs (with the imam, to make up, the first tashahhud once you have two, the last at the end); Jumu'ah shows the article's line on it instead. Then how to join the imam, what catches a rak'ah, the congregation and Jumu'ah, what to recite and the warnings, with buttons to «سجود السهو» and the full article. Nothing stored. Every text is copied word for word from «المسبوق: إدراك الركعة وقضاء ما فاته» in learn.json (`masbuq.json`, the same file in both repos). `test/masbuq_test.dart`.
- «ألوان حسب وقت الصلاة» (on by default; a switch and six colour chips in «الإعدادات» › «المظهر», Store/localStorage `timeColors`): the main colour, the page, card, paper and edge colours and the main banners (`G.primary`, `G.dusk`) follow the part of the day by the prayer times: الفجر violet, الضحى the olive, الظهر teal, العصر amber, المغرب rose, العشاء night blue. The app: `DayTime`/`dayTones` in theme.dart, `C.time`, `TimeColors` (lib/services/time_colors.dart) picks the part from the city's times, switches at the next prayer with a timer, checks again on return to the app and when the city changes. The site: `DAY_TONES`/`DAY_TIME` in src/theme.ts, picked from the cached `day` timings when the page opens (styles are built once). Content named olive keeps `G.olive`/`G.oliveDeep` (the «زيتوني» share theme, greeting cards, podcast categories). Every tone keeps the olive's contrast; `test/time_colors_test.dart` checks each pair and walks every screen once in one of the other tones.
- «صور تفاعلية» (v1.62.6): every feature is shown as a small full-colour picture, 58 of them (tool/feature_pictures.mjs writes assets/pictures/*.webp to both repos, the site's featurePictures.ts and the app's feature_picture_data.dart; tool/feature_glyphs.mjs maps names, Material icons and Ionicons to them, a live count after a name such as «صلواتي ٣/٥» ignored). Tiles, icon squares, the home cards and shortcuts show the picture; controls (back, play, copy, delete, the kids' «لا تفعل» list) keep their icon. A picture answers a touch: it leans toward the finger and sinks, a gleam crosses it, and it springs back (a tile's press plays the gleam and a hop); a feature switched off (the muted colour) shows it greyed out. App FeaturePicture in lib/widgets/feature_glyph.dart, site src/components/FeaturePicture.tsx.
- «المسبحة» (v1.62.6) is a real misbaha: 33 wooden beads and the head bead with its tassel on one string. A tap counts one bead (the loop turns, the bead reaching the bottom pops and turns gold); the beads can also be pulled round with a finger or the mouse, one count per bead that passes, however fast. A round of 33 turns them all gold and glows, then the head bead passes the bottom; a thin gold ring inside shows the target. App lib/widgets/misbaha.dart, site src/components/Misbaha.tsx.
- «صلاة الاستخارة» (v1.62.6, route `/istikhara`, after «فاتتني ركعة» in «المزيد»): the matter written in «ما حاجتك؟» shows in brackets after each «هذا الأمر» of the dua, where the article says to name it; the hadith, «كيفيتها», the note on «أو قال» and «تنبيهات». «سجّل استخارتي» keeps it in «استخاراتي» on the device (Store/localStorage `istikhara`: `[{m, d, o?}]`, newest first, last 50) with «تيسّر لي» / «صُرف عني» and delete. Texts word for word from «صلاة الاستخارة» in «المرجع الديني» (istikhara.json in both repos).
- Names in full (v1.62.6): a name added to «أحبابي» needs three parts (the name, the father's, the grandfather's), checked before anything is sent, with «اكتب الاسم ثلاثيًا…» (app lib/util/names.dart, site src/names.ts; the server's nameParts in app.js answers `invalid_name` for one that is not). «عبد…/أبو…/أم…/آل…» and «…الدين/…الله» make one part, «بن/بنت» and leading titles or relation words are not parts. A name from before that the server refuses stays in «أحبابي» with no retry.
- «المتون المشروحة» (list `/matn`, a text `/matn/<id>`, a lesson `/matn/<id>?e=<explanation>&l=N` in the app and `/matn/<id>/N?e=<explanation>` on the site; the old `/nuniyya` addresses open the Nuniyya there; in «المزيد» after «احفظ الأربعين» and in search): texts with a sheikh's full audio explanation, the text on screen while he explains it. The list searches every text at once; each card gives its verses or paragraphs, lessons and hours. A text page has «اختر الشرح» chips when it has more than one explanation (Store/localStorage `matnExpl.<id>`), «أكمل الاستماع» (Store/localStorage `matnLast.<id>.<explanation>`), «ابحث في الأبيات/المتن» that marks the words, and the tabs «الدروس الصوتية» and «القصيدة كاملة»/«المتن كاملًا» with the section headings. A unit opens «اسمع شرحه في الدرس N» (plays from about where it is explained), «شاركه صورة» and «انسخه». A lesson page shows the units it explains and marks the one being explained as it plays, following it until you scroll yourself («البيت الذي يُشرح الآن»/«الفقرة التي تُشرح الآن» brings it back); a tap plays from a unit; the queue runs on into the next lesson and the page goes with it. A repeated sitting (the sheikh going over earlier verses again) keeps its own range and is left out of the others'. The texts: the Nuniyya of Ibn al-Qayyim (5,829 verses, 189 sections), and, once aligned, «ثلاثة الأصول» and «كتاب التوحيد», all from OpenITI (CC BY-NC-SA 4.0), with Sheikh Ibn Uthaymeen's explanations streamed from the Internet Archive (and downloadable). `tool/mutun.mjs` lists the texts and explanations; `tool/transcribe_lessons.mjs` runs whisper.cpp over each lesson (used only to place the text, never shown); `tool/align_nuniyya.mjs` (poem) and `tool/align_text.mjs` (prose) match it to the text into `tool/mutun/<id>_<explanation>.json`; `tool/build_mutun.mjs` writes mutun.json and matn_<id>.json to both repos. A lesson that could not be placed shows a note and plays whole.

## v1.62.2 (app and web): more, round by round

- «أكمل من حيث توقفت» on the series cards («استمع إلى السيرة»): each series shows «أكمل من الحلقة ٧ من ٤٠» and a thin progress bar, and a tap goes on from there (the player then goes on inside the episode); once the last is heard, «أتممتَ السلسلة، اضغط لتبدأها من جديد». App: `seriesProgress` from the player's history (`History`, a finished episode kept at 0). Web: `seriesProgress` from each episode's saved position (`posKey`, now exported), finished within its last 20 seconds. `test/series_listen_test.dart` (4).
- «شارك القصة» at the end of every story page (the prophets, the Companions, the Qur'an's and the Sunnah's stories), with «مَنْ دَلَّ عَلَى خَيْرٍ فَلَهُ مِثْلُ أَجْرِ فَاعِلِهِ» (رواه مسلم) under it. It sends the story's name, title and summary and a link that opens that story on the website, where anyone can read it without the app (`storyShareText` in both, `storySitePaths` in the app). `test/story_share_test.dart` (2).
- «الشمائل المحمدية»: every hadith (in a chapter, in search results and «من شمائله ﷺ اليوم») has «مشاركة كصورة» beside «نسخ»: the designed card with «من شمائله ﷺ · <chapter>» as its label and the book and number as its source (`shamailShare` in both). `test/shamail_share_test.dart` (2).
- «شارك فرحتك بالختمة»: once a khatma is finished, its screen also says how many days it took («أتممتها في ٢٧ يومًا») and offers the designed card «أتممتُ ختمة القرآن في ٢٧ يومًا» with «الحَمْدُ لِلَّهِ الَّذِي بِنِعْمَتِهِ تَتِمُّ الصَّالِحَاتُ» (رواه ابن ماجه وحسّنه الألباني). Fix: «أنهيت ورد اليوم» on the last day reached page 604 without counting the khatma; both now go through `advanceKhatma`, which counts it once and keeps `finishedAt` (`khatmaDays`, `khatmaShare` in both). `test/khatma_finish_test.dart` (3).
- Picked ayat are one unbroken run (`pickStep` in both): tapping a later ayah picks it and every ayah between (29 then 31 picks 30 too, «حُدّدت معها الآيات التي بينهما»); none before the first; only the first or the last can be let go («الآيات المحدّدة متتالية: ألغِ من أولها أو من آخرها»). «تحديد ما بينها» is gone, there is never a gap. Tests in `test/ayah_clip_test.dart`.
- Names in «أحبابي» with no death date (added before it was asked): a moment after opening, once a day, a sheet «أضف تواريخ وفاة أحبابك» lists them, each with its date; a published one gets it on the server too (`UndatedNames` in the app, `undatedNames`/`setUndatedDate`/`shouldAskUndated` and `UndatedPrompt` on the web). App only: a reminder every day, 20 minutes after Asr, «أضف تاريخ وفاة أحبابك», until every name has its date (`Notify.undatedPlan`, ids from 4660000; three of them on iPhone). `test/undated_names_test.dart` (5).

## v1.62.1 (app and web): the Qur'an's stories and the Seerah told aloud, and more voices

- «استمع إلى السيرة» on «السيرة النبوية» (`SeriesListen` + `StoryAudio.seerah`, web `SeriesListen` + `seerahAudio`): five whole series, one row each («نور» لمصطفى حسني، د. طارق السويدان، د. راغب السرجاني، الشيخ عثمان الخميس، «السيرة حياة» لعمرو خالد). A tap plays from the first episode with the rest in order; «كل الحلقات» opens the series under «البودكاست».
- More voices on the story pages: د. طارق السويدان's «قصص الأنبياء» (the same catalogue series as his Seerah; `StorySeries.only` keeps each list to its own episodes), «صور من حياة الصحابة» (Podcast Record), «صور من حياة الصحابيات» (عبد الرحمن رأفت الباشا's book, Podcast Record) الشيخ مصطفى دياب's lessons and «العشرة المبشرون بالجنة» (إسلام أون لاين); «في ذاكرة الإسلام» (بوديو) adds a voice to four of the Qur'an's stories. Two catalogue series share a title, so `StorySeries.author` tells them apart. `companionAliases` finds أم سليم as «الغميصاء بنت ملحان» and نسيبة بنت كعب as «نسيبة المازنية». 29 of the 32 Companions now have audio (not حمزة، عمار بن ياسر، سمية).
- «استمع إلى القصة» on the Qur'an's stories (`StoryAudio.quranStory`, web `quranStoryAudio`): «قصص من القرآن» from إذاعة قطر (presented by الشيخ د. يحيى بطي النعيمي) and عمرو خالد's «قصص القرآن» in two parts. Their episodes are titled by number, so `StorySeries.byDescription` matches the story's words in the description too, and the card shows the description under such a title. 19 of the 20 stories have episodes (all but «قوم سبأ وسيل العرم»). The Sunnah's stories and the kids' corner get none: no series tells them one by one.
- «اسمع الحكاية كاملة مع أهلك» at the end of the kids' stories (`StoryAudio.kidsStory`, web `kidsStoryAudio`): the prophets' and the Qur'an's stories, from the storytelling series only («حكاية مسموعة»، إذاعة قطر), none for the Seerah and Sunnah ones. `StoryListen` takes a title.
- `test/story_audio_test.dart` (9), `test/series_listen_test.dart` (2).

## New in v1.61.0 (app and web): death dates and their yearly reminder, «ختمة جماعية», «رابط الدعاء», a dedicated Quran video

| Feature | Flutter | Web | Notes |
|---|---|---|---|
| Death date required | `screens/deceased.dart` (`_add`, `pickDeathDate`, `_setDate`) | `(tabs)/deceased.tsx` | Asked when a name is added (1900 to today); sent with a published name (`POST /api/deceased {date}`, the server checks it is a real day). Older names get «+ أضف تاريخ الوفاة» (`POST /api/deceased/:id/date`, owner only); the admin sets or clears it in «الأسماء». Old app versions send no date and are still accepted. |
| Anniversary reminder | `services/anniversaries.dart`, `services/notify.dart` (`anniversaryPlan`) | banner only | Once on the day, ten minutes after Dhuhr (the user asked for once, not with every prayer), for the approved names (`GET /api/deceased/anniversaries`, fetched for 16 days and kept for no network) and this phone's own dated names; several names make one notification. No switch in the app (the phone's own settings can still block notifications). 29 February is remembered on the 28th in other years. |
| Anniversary badge and banner | `deceased.dart` (`annivBadge`, `_todayCard`), `home.dart` | same | «ذكرى وفاته اليوم» on the name, «اليوم ذكرى وفاة …» on the tab and on home. |
| «ختمة جماعية» | `screens/group_khatma.dart` | `khatma/[code].tsx` | Started from a dua page; 30 juz' to take, read and give back (`/api/khatma/:code/take|done|release|next`); a taken juz' unread for 3 days is free again; «ابدأ ختمة جديدة» when all 30 are read. Shared by `https://sadaqa-zeta.vercel.app/khatma/<code>`; «انضم برابط ختمة» in «أحبابي». |
| Share menu on a dua page | `deceased.dart` (`_shareMenu`) | `deceased/[id].tsx` | «رابط الدعاء» (published names: `/deceased/p-<id>`, prayed and counted without the app), «بطاقة دعاء», «ختمة جماعية», «فيديو قرآن له/لها». |
| Ayah video | `services/ayah_clip.dart`, `widgets/ayat_share.dart` | `src/ayahVideo.ts`, `src/components/AyatShare.tsx` | The site link is gone from every slide; an optional «إهداء» is drawn on the first slide (kept 3.8 s). Not on the image share. |

## New in v1.48.0 (app and web): dark mode readable everywhere, «الأرباع» in the mushaf index, «بطاقات السور», «أوائل الأرباع» and «اختبار السور»

- **Dark mode fix.** The mushaf index rows were white under the theme's pale text in dark mode («السور» showed blank rows on the iPhone).
  - In the app, hard-coded white surfaces became `C.card`, and white labels on accent fills now use the deep fills (`C.primaryFill`, `C.goldFill`, `C.fill(c)`). A theme-wide `filledButtonTheme` does the same for every `FilledButton`.
  - Content colours (a time of day, a season) go through `C.deep(c)` (a fill under white text, 4.5:1) or `C.ink(c)` (text on a card in either theme).
  - Fixed: tracker, calendar, «أوقات الفضل», kids teacher, plans, seasons, salawat, sunnah, weekly report and about fifteen more.
- **`test/contrast_test.dart`**: opens every route in `routes.dart` (and the tabs) in light and dark and fails if any text is below 3:1 against what is painted behind it.
  - It also opens the mushaf index; with the old white rows put back, it fails on «سُورَةُ ٱلْفَاتِحَةِ» at 1.18.
  - Skipped: `/alarm`, `/qibla`, `/radio`, `/recite-write`, `/mosques` and `/settings`, which need the phone.
- **Mushaf index**: a «الأرباع» tab, with the 240 quarters, their first words, label, surah and ayah, and the current quarter marked. Also:
  - A page number typed in the box (Arabic or Western digits) shows «صفحة N» to jump there. On «السور» this is only above 114, the surah numbers.
  - Search reads Arabic digits.
- **«بطاقات السور»** (/surah-cards, `screens/surah_tools.dart` `SurahCardsScreen`): each surah's order, ayahs, pages (first and last), juz', rank by ayah count, sajdas and first ayah, with «اقرأها في المصحف».
  - Search and filter chips: الكل، المكية، المدنية، فيها سجدة.
  - Everything is counted from quran.json; nothing is typed by hand.
- **«أوائل الأرباع»** (/arbaa, `ArbaaScreen`): the first words of the quarters, juz' by juz'. Tap a quarter to open it in the mushaf; tick the ones you know (Store `arbaaKnown`).
  - Its quiz (`ArbaaQuizScreen`, best score in `arbaaQuizBest`) asks about the quarters of that juz' and the ones next to it: the first words of a quarter, or the quarter for some first words.
  - Quarters that open with the same words (16/104/218/219, 47/141, 66/148, 159/162, 187/201) are only asked the first way.
- **«اختبار السور»** (/surah-quiz, `SurahQuizScreen`, `surahQuizBest`): ten questions on which surah an ayah opens, the next surah, the number of ayahs, the juz' a surah starts in, and a surah's order.
  - Only surahs whose first ayah is theirs alone are asked about. Makki/madani is not asked, since scholars differ on some surahs.
- The three are on the Quran tab (45 tiles, 15 full rows), in «المزيد» › «القرآن الكريم» and in `searchPlaces`.
- **Tests.** `test/surah_tools_test.dart` (16): the counted facts (114 surahs, 6236 ayahs, 240 quarters, 86 makki, al-Baqara pages 2–49 and juz' 1–3, 15 sajdas), a hundred random rounds of each quiz with clear answers, and the three screens and the index tab in both themes. `flutter analyze`: no issues. `flutter test`: 439 pass.

## New in v1.49.0 (app and web): «خريطة قراءتي», «موضع آية», «سور الصلوات» and a last-ayah question

- **«خريطة قراءتي»** (/reading-map, `screens/surah_tools.dart` `ReadingMapScreen`; web `app/reading-map.tsx`): the 604 pages, juz' by juz', with the pages read filled in.
  - Read from the same log as «إحصائيات القراءة» (`pagesRead`, the last 120 days).
  - Tap a juz' to open its first unread page.
  - A page shared by two juz' goes to the later one (`SurahData.juzOfPage`, web `juzOfPage`), so juz' 1 has 21 pages and juz' 30 has 23.
  - «إحصائيات القراءة» has a «خريطة قراءتي» button.
- **«موضع آية»** (/ayah-finder, `AyahFinderScreen`; web `app/ayah-finder.tsx`): a surah and an ayah number show the ayah with its page, juz', hizb, quarter and sajda.
  - The search box also takes «٢:٢٥٥», «2/255», «البقرة ٢٥٥» or «سورة البقرة ٢٥٥».
  - «السابقة»/«التالية» cross into the next surah.
  - Also: «افتحها في المصحف» and «آية عشوائية».
  - Helpers: `SurahData.ayah`, `juzOf` and `quarterOf`; on the web, `ayahAt` and `quarterOf`.
- **«سور الصلوات»** (/prayer-surahs, `PrayerSurahsScreen`; web `app/prayer-surahs.tsx`): fourteen authentic reports of what the Prophet ﷺ recited in particular prayers. Each has its hadith reference, and each surah or ayah opens in the mushaf.
  - Covered: Fajr, the Fajr sunnah, Fajr on Friday, Jumu'ah, the Eids, Maghrib, Isha, Witr and the two rak'ahs after tawaf.
  - The data is generated from one list into `lib/data/prayer_surahs.dart` and `src/prayerSurahs.ts`. Every number was checked against the hadith text on sunnah.com and dorar.net (Muslim by Fuad Abd al-Baqi's numbering).
    - Muslim 456 quotes «والليل إذا عسعس» (81:17), not the opening of at-Takwir.
    - Muslim 727 has 3:52 in one wording and 3:64 in another; both are shown.
    - The Maghrib-sunnah report (Tirmidhi 431) is left out: its chain has a narrator many graded weak.
  - On a Friday the screen opens on «الجمعة والعيد».
- **«اختبار السور»** gains a sixth kind: «هذه آخر آية في أي سورة؟». It asks only about surahs whose last ayah is theirs alone.
- The three new screens are on the Quran tab (48 tiles, 16 full rows), in «المزيد» › «القرآن الكريم» and in `searchPlaces`; on the web, in «المزيد» and `src/search.ts`.
- **Web fix:** `PrevNext` (src/stories/ui.tsx), used by the stories, Nawawi and Qudsi pages, had white text on the pale dark-mode accent (2.0:1). Its filled side now uses `deepOf(color)` and its outlined side `inkOf(color)`. `PrevNextBar` takes an optional label («السابقة»/«التالية»).
- **Tests.** `test/surah_tools_test.dart` now has 24 tests:
  - Ayat al-Kursi is on page 42, juz' 3, «الحزب ٥»; the thirty juz' add up to 604 pages.
  - Every prayer-surah reference is a real surah or ayah.
  - The last-ayah question has one right answer.
  - The three screens work in both themes.
  - The old quiz test could pick Ta-Ha or Ya-Sin by mistake (their first ayah is also their name); fixed.
  - `contrast_test.dart` covers the new routes in both themes.
  - `flutter analyze`: no issues. `flutter test`: 453 pass.
  - On the web, a contrast check in both themes of the new pages and of the pages using `PrevNext` found no text below 3:1.

### The web (sadaqa/, v1.48.0)
- Same fixes and features: `src/surahTools.ts` (same counting), `src/components/SurahQuiz.tsx`, `app/surah-cards.tsx`, `app/arbaa.tsx`, `app/arbaa-quiz.tsx` (?juz=) and `app/surah-quiz.tsx`. They are in «المزيد» › «القرآن الكريم» and in `SEARCH_PLACES`. `SAJDA_KEYS` is exported from `src/mushaf.ts`.
- The «الأرباع» tab of `QuranIndexSheet` now marks the current quarter.
- `deepOf` and `inkOf` in `src/theme.ts` do what `C.deep` and `C.ink` do in the app. They are used for the «الآن» badge and times on «أوقات الفضل».
- In dark mode, typed text was black in 13 search boxes (names, Quran search, hadith check, zakat, the shared `listStyles.search`…). They now set `color: C.text`.
- A browser check of 100 pages in dark mode found no text below 3:1.
- `APP_VERSION` is 1.48.0.

## New in v1.47.0 (app and web): «النار في القرآن», «التوبة في القرآن», «العلم في القرآن», «الكفارات», 10 more «هل تعلم؟» facts, 12 more channels, 12 more reciters in 18 sets and 18 more muezzins

- **«النار في القرآن»** (/nar, `assets/data/nar.json`, `narBook`): 59 places in 8 groups.
  - The groups: أسماؤها ودركاتها 8, أبوابها وخزنتها 6, وقودها وشدة حرها 7, طعام أهلها وشرابها ولباسهم 8, ألوان عذابهم 8, حوار أهلها وندمهم 7, أعمال تُدخل النار 8, النجاة منها والاستعاذة بالله 7.
  - Banner: «فأنذرتكم نارًا تلظى» (92:14). They cite al-Bukhari 1417, 3260, 3265, 4522, 4730, 4848, 6478, 6487, 6551 and 6564.
- **«التوبة في القرآن»** (/tawba, `assets/data/tawba.json`, `tawbaBook`, about repentance and asking forgiveness): 58 places in 8 groups.
  - The groups: دعوة الله عباده إلى التوبة 7, سعة رحمته ومغفرته 8, توبة الأنبياء واستغفارهم 8, شروط التوبة وصفات التائبين 7, ثمرات التوبة والاستغفار 7, توبة أقوام وأفراد 7, متى لا تنفع التوبة 7, أدعية الاستغفار في القرآن 7.
  - Banner: «ومن يعمل سوءًا أو يظلم نفسه ثم يستغفر الله يجد الله غفورًا رحيمًا» (4:110). They cite al-Bukhari 526, 1145, 3470, 4141, 4418, 4635, 6306, 6307, 6309 and 7507.
- **«العلم في القرآن»** (/ilm, `assets/data/ilm.json`, `ilmBook`): 60 places in 8 groups.
  - The groups: فضل العلم وأهله 8, القراءة والكتابة 7, علم الله المحيط 7, ما علّمه الله أنبياءه 8, التدبر والتفكر والتعقل 7, آداب طلب العلم والسؤال 8, القول على الله بغير علم 7, العمل بالعلم وثمرته 8.
  - Banner: «وقل رب زدني علمًا» (20:114). They cite al-Bukhari 3, 71, 73, 79, 100, 122, 3461, 4937, 5027 and 5060.
  - The famous ayat on knowledge were already in other books (96:1–5 in rasul, 68:1 in aqsam, 39:9 in asila, 58:11 in nidaa, 35:28 in kawn, 2:31–33 in malaika), so this book keeps to the ones that were left.
- The bodies of all three are shortened from Ibn Kathir and as-Sa'di. Every al-Bukhari number was fetched from the hadith server and each quoted phrase found in its text, and I read all 177 items.
- No ayah of the three new books is in any other book, and no banner ayah is one of its book's items. A test checks both, and that every hadith cited in them is al-Bukhari's with its number. All three are in `ayatTopicBooks` (now 22, 1,122 items), so each has a quiz, search, read ticks and a place in «موضوعات القرآن» and «اختبار شامل».
- **«الكفارات»** (/kaffarat, `assets/data/kaffarat.json`, `lib/screens/kaffarat.dart`): كفارة اليمين، كفارة النذر، كفارة الجماع في رمضان، كفارة الظهار، كفارة القتل الخطأ، فدية الأذى في الإحرام، فدية العاجز عن الصيام.
  - Each card shows a one-line summary. Opened, it shows when the expiation is due, its steps in order (or which ones you choose between), the ayah from the bundled mushaf with «في المصحف», the hadith with its number (al-Bukhari 6622, 6696, 1936, 1814, 1816, 4505; Muslim 1645), and notes on the well-known differences.
  - «حاسبة الإطعام» works out how many poor people to feed (10, 10, 60, 60, 6, or one a day) times a count, and, when given the cost of one meal, the rough total. It says that money instead of food is the Hanafi view only. Its choices stay on the device (`kaffarat`).
  - It is in «المزيد» › «أدوات» after «حاسبة المواريث», and in the search.
- **Quran tab: 42 tiles** (14 full rows): the three books after «الشيطان في القرآن». «المزيد» › «القرآن» has the same three, and the search has all four places. «اختبار شامل» also matches النار، التوبة and العلم.
- **«هل تعلم؟»: 297 (+10)** (q115–q124). Every count is of whole words in `quran.json` (`scratchpad/dyk/c147.js`), and a test counts them again:
  - «جهنم» 77 times in 39 surahs.
  - «سقر» 4 times in 2 surahs, «الحطمة» twice, «لظى» once, «هاوية» once.
  - Seven gates (15:44), and «ادخلوا أبواب جهنم» in 3 surahs.
  - «عليها تسعة عشر» (74:30–31).
  - «التوّاب» 11 times in 6 surahs, 9 of them with «الرحيم»; «التوّابين» once.
  - «توبوا إلى الله» to the believers twice (24:31, 66:8).
  - «العلماء» twice (35:28, 26:197).
  - «رب زدني علمًا» once, with Ibn Hajar's remark in Fath al-Bari.
  - «أكثر الناس لا يعلمون» 11 times in 7 surahs, «أكثرهم لا يعلمون» 15 times in 12 surahs.
- **Channels: 349 (+12).** I fetched each new feed again before the merge: status 200, 15 videos each, the newest at most 129 days old.
  - العلماء والدعاة +5: أ.د. عبد الرحمن السند، د. وليد المنيسي، د. أحمد عبد المنعم (هدى للناس)، الشيخ عبد الله الكندري، د. عبد الله العنقري (his own accounts link the channel).
  - القرّاء والتلاوات +2: محمد الغزالي، محمد ديبيروف.
  - المؤسسات الدينية +1: أزهر بودكاست (featured on al-Azhar's official channel).
  - للأطفال +1: جيل قدوة (lives of the Sahaba for older children; no music).
  - بالإنجليزية +3: Ibrahim Khan, Islamic Center of Irvine, Institute of Knowledge.
  - I left out six of the agent's 18: مؤسسة طابة (academic forums), الوليد الشعبان (run by a student), مصطفى حسين (standing unknown), مزامير هجر (a collection), عالم الأطفال (a sectarian lean and clickbait titles), and Ali Albarghouthi (not shown to be official). The agent's report and its list of rejected channels are in `scratchpad/ch9/`.
- **Reciters: 159 bundled (+12) and 61 attached riwayat; 27,411 files** (`assets/data/extra_reciters.json`, from dhikr365's Internet Archive uploads that mirror eTilawa, with each identity from Midad's scholar pages):
  - هاني رضوان (Hafs, al-Duri from al-Kisa'i, al-Bazzi), أحمد نصر الله (Hafs, al-Duri from al-Kisa'i), إسلام عاطف (Ibn Wardan), السعيد حسن غانم (al-Duri from Abu Amr; Ruways and Rawh read together), كمال المروش المغربي (Khallad), محمد عقبة الأزهري (Khalaf), إسماعيل بن إبراهيم الزكي (Hafs, Warsh from al-Asbahani), عبد العزيز محمد سويلم (Warsh), حمزة محمد الحبشي (Qalun), أبو بكر علي أحمد الظبي (Hafs, Warsh), أحمد الهادي العالم (Qalun), أبو بكر عطية عبد المتعال حجاجي (al-Bazzi).
  - All 2,038 new files answered `206 audio/mpeg` with the size archive.org lists, at 65–187 kbps, each 0.6–1.6× its set's median length, with no silent tail over 3.5 s. No set matches a QuranicAudio, mp3quran or bundled set. I fetched a random surah of each of the 18 sets again: 18 of 18.
  - Left out: محمد الأطرش (a Taraweeh set, and a "Hafs" that conflicts with Midad), محمد إرشاد مربعي (long silent tails), and the 32 kbps or incomplete sets of the new reciters. The old 208 entries are unchanged.
- **Muezzins: 128 (+18), 51 with a Fajr adhan** (`assets/data/muezzins.json`, app only; the web has no adhan):
  - الحرمان +8: عمر سنبل، محمد العمري، تركي الحسني، عبد الله الحنيني، أسامة الأخضر، أحمد عفيفي، محمد ماجد حكيم، أحمد بصنوي.
  - مصر +6: طه الفشني، عبد الفتاح الشعشاعي، راغب مصطفى غلوش (low bitrate, marked `low`)، الشحات محمد أنور، محمود عبد الحكم، إبراهيم جبر أبو رحيق.
  - المسجد الأقصى: بلال أبو الضبعات. السعودية: حسن صلاح بعلول. تركيا: أنور دومان. كولومبيا: محمد حمود.
  - Every recording and Fajr file answered `206 audio/mpeg` with its listed size when I fetched it again (archive.org gave a few passing 502s). On the emulator, عبد الله الحنيني's preview played. Left out: a 63-second narrow-band recording (عبد الله الغريري), and أسامة الأخضر's Fajr file (the first Fajr adhan, saved through a video downloader).
- Tests: `test/content_v147_test.dart`.

### The web (sadaqa/, v1.47.0)
- The three books are in `AYAT_BOOKS` (`src/ayat/books.ts`), with routes `app/nar.tsx`, `app/tawba.tsx` and `app/ilm.tsx`, item pages and quizzes. They are also in «المزيد» › «موضوعات القرآن» and in `SEARCH_PLACES`.
- «الكفارات» is `app/kaffarat.tsx`, the same screen with the same data file, in «المزيد» after «حاسبة المواريث» and in `SEARCH_PLACES`.
- `nar.json`, `tawba.json`, `ilm.json`, `kaffarat.json` and `did_you_know.json` are byte-identical to `assets/data`. `DATA_VERSION` is 4, so phones that kept the old copies fetch them again.
- `src/data/channels.ts` has the same 349 channels as `assets/data/channels.json` (cmpch.js: 0 differences), and `public/data/extra_reciters.json` is byte-identical to the app's.
- `APP_VERSION` is 1.47.0.

## New in v1.46.0 (app and web): «محمد ﷺ في القرآن», «القلوب في القرآن», «الشيطان في القرآن», «حاسبة المواريث», 10 more «هل تعلم؟» facts, 14 more channels and 9 more reciters in 24 riwayat

- **«محمد ﷺ في القرآن»** (/rasul, `assets/data/rasul.json`, `rasulBook`): 59 places in 8 groups.
  - The groups: اسمه وصفاته 8, رسالته وعمومها 7, نداء الله له 6, مواساته وتثبيته 8, من سيرته في القرآن 10, حقوقه على أمته 9, خصائصه وفضله 7, أزواجه وبيته 4.
  - Banner: «وما أرسلناك إلا رحمة للعالمين» (21:107). They cite al-Bukhari 15, 335, 614, 1241, 3532, 3535, 3653, 4612, 4837 and 4964.
- **«القلوب في القرآن»** (/qulub, `assets/data/qulub.json`, `qulubBook`): 60 places in 8 groups.
  - The groups: القلب السليم ومكانته 6, الذكر وطمأنينة القلوب 6, أمراض القلوب 9, الختم والطبع والأقفال 8, هداية القلب وثباته 8, الأخوة وسلامة الصدور 7, أعمال القلوب 8, القلوب بين يدي الله 8.
  - Banner: «إن في ذلك لذكرى لمن كان له قلب أو ألقى السمع وهو شهيد» (50:37). They cite al-Bukhari 1, 16, 33, 52, 4547, 4889, 5269, 6065, 6407 and 7391.
- **«الشيطان في القرآن»** (/shaytan, `assets/data/shaytan.json`, `shaytanBook`): 55 places in 7 groups.
  - The groups: عداوته وقسمه على الإغواء 9, خطواته ومداخله 9, تزيين الباطل وإلقاء الشبهات 6, أولياؤه وقرناؤه 7, مع آدم وفي القصص 10, الحصن منه 8, تبرّؤه وعاقبة أتباعه 6.
  - Banner: «ولا يصدنكم الشيطان إنه لكم عدو مبين» (43:62). They cite al-Bukhari 3210, 3271, 3276, 3292, 3293, 5017, 6115, 6290 and 7072.
- The bodies of all three are shortened from Ibn Kathir and as-Sa'di. Every al-Bukhari number was checked on the hadith server, and I read all 174 items.
- No ayah of the three new books is in any other book, and no banner ayah is one of its book's items. Tests check both. All three are in `ayatTopicBooks` (now 19, 945 items), so each has a quiz, search, read ticks and a place in «موضوعات القرآن» and «اختبار شامل».
- **«حاسبة المواريث»** (/mawarith, `lib/util/mawarith.dart` for the rules, `lib/screens/mawarith.dart` for the screen):
  - Who died (a man or a woman), the estate, the spouse, then counters for the heirs: children and grandchildren (through sons), parents and grandparents, and behind «الإخوة والأعمام» full, paternal and maternal siblings, nephews, uncles and cousins (through the father's line). 23 kinds of heir in all.
  - It works in exact fractions and follows the majority view: الحجب، الفروض، التعصيب (sisters become residuaries with daughters), العمريتان، المشتركة (the Maliki and Shafi'i view, with a note that the Hanafis and Hanbalis give the full brothers nothing), العول، and الرد (never to a spouse).
  - It shows أصل المسألة, what it rose to after العول, what it ends at (تصح من), each heir's share with the reason, its sahm, percentage and amount, who is blocked and by whom, what is left with no heir, and notes. The share can be sent as text, and «آيات المواريث» opens the Mushaf at an-Nisa' 11.
  - A grandfather with full or paternal siblings is not computed, because the scholars differ there; it says so and points to a scholar. So do a husband and a wife together.
  - The banner hadith is «ألحقوا الفرائض بأهلها، فما بقي فهو لأولى رجل ذكر» (al-Bukhari 6732). It always ends with: the estate is divided after the burial costs, the debts, and a will of up to a third to a non-heir.
  - `test/mawarith_test.dart` holds 22 textbook cases: al-Minbariyya (24 rising to 27), the two Umariyyas, Ibn Mas'ud's case (al-Bukhari 6736), radd in quarters and fifths, al-Mushtaraka, the blocking chain, the grandmothers, and every result summing to one.
  - It is in «المزيد» › «أدوات» after «حاسبة الزكاة», and in the search. «قضاء الفوائت» moved from «عبادات» to «أدوات».
- **Quran tab: 39 tiles** (13 full rows): the three books after «آيات الكون». «المزيد» › «القرآن» has the same three, and the search has all four places. «اختبار شامل» also matches النبي، القلوب and الشيطان.
- **«هل تعلم؟»: 287 (+10)** (q105–q114). Every count is of whole words in `quran.json` (`scratchpad/dyk/c146.js`), and a test counts them again:
  - «محمد» 4 times and «أحمد» once.
  - «يا أيها النبي» 13 times in 6 surahs, «يا أيها الرسول» twice in al-Ma'ida; he is never called by his name.
  - «سراجًا» 4 times: three for the sun, once for the Prophet ﷺ.
  - The heart (قلب، قلبين، قلوب with their endings) 132 times in 43 surahs; «قلوبهم» 65 of them.
  - «بقلب سليم» twice.
  - «عليم بذات الصدور» 12 times in 11 surahs.
  - «إبليس» 11 times in 9 surahs.
  - «الشيطان» 70 times and «الشياطين» 18 times.
  - «خطوات الشيطان» 5 times in 3 surahs.
  - «وسوس» and «الوسواس» 5 times in 4 surahs.
- **Channels: 337 (+14).** I fetched each new feed again before the merge: status 200, 15 videos, newest at most 37 days old.
  - العلماء والدعاة +4: أ.د. غازي العتيبي، الشيخ عبد الله القصير، الشيخ صالح اللحيدان، الشيخ عبد الله الغديان. The last two are Kibar al-Ulama project channels, like the app's Ibn Baz and العباد.
  - القرّاء والتلاوات +6: عبد العزيز العسيري، طه الفشني، عبد القادر العثمان، محمد عبد الحكيم العبد الله (Warsh and Shu'ba)، عمر الدريويز، عبد العزيز الأحمد.
  - المؤسسات الدينية +3: إذاعة نداء الإسلام، قناة المجد للقرآن الكريم، شبكة الألوكة.
  - بالإنجليزية +1: EPIC Masjid.
  - I left out five of the agent's 19:
    - مصطفى الشريف, الفريح and الهندي: weak or unshown ties.
    - Al-Maqasid: sung poetry.
    - روضة للأطفال: its songs could not be checked, and it has had no upload for 166 days.
  - The agent's report is in `scratchpad/ch8/`.
- **Reciters: 147 bundled (+9) and 61 attached riwayat; 25,373 files** (`assets/data/extra_reciters.json`, all from the Internet Archive, mirroring eTilawa, with identities from Midad's scholar pages):
  - عدين شهزاد رحمن (Shu'ba, Warsh from al-Azraq, al-Bazzi, al-Duri from Abu Amr, Khalaf, Khallad), محمد بن عمر الجنايني (Hafs, Qalun, Warsh, al-Duri), عبد الله بن صالح العبيد (Warsh, Khalaf), عثمان الصديقي (Hafs, Susi), حازم خليل غريب (al-Bazzi, Qunbul), ياسر العتبي (Susi, Ruways), أحمد بن مهيوب المجيدي (Hafs, Qalun), محمد بن يحيى الطاهر (Qalun, Ibn Dhakwan), رياض عدنان الصعب (Qalun, al-Bazzi).
  - All 2,728 new files answered `206 audio/mpeg` with the size archive.org lists, at 66–192 kbps. Files cut short were left out: 7 surahs across 4 sets. No set matches a QuranicAudio, mp3quran or bundled set. I fetched the first, middle and last surah of all 24 sets again: 72 of 72.
  - Left out:
    - أحمد عيسى الحبيب: files that end on whole minutes, with long silences.
    - الطاهر's Hafs and al-Duri from al-Kisa'i: the two share the same files.
    - المجيدي's Khalaf: its labels conflict.
    - هتلان الهتلان: 32 kbps.
    - The agent's report is in `scratchpad/rec9/`.
- Tests: `test/content_v146_test.dart` and `test/mawarith_test.dart`. `test/content_v145_test.dart` now asks for at least 16 books, not exactly 16.

### The web (sadaqa/, v1.46.0)
- The three books are in `AYAT_BOOKS` (`src/ayat/books.ts`), with routes `app/rasul.tsx`, `app/qulub.tsx` and `app/shaytan.tsx`, item pages and quizzes. They are also in «المزيد» › «موضوعات القرآن», in `SEARCH_PLACES`, and in «موضوعات القرآن».
- «حاسبة المواريث» is `app/mawarith.tsx` with the rules in `src/mawarith.ts`, a port of the Dart rules. `npx tsx scripts/mawarith-check.ts` runs the same textbook cases. It is in «المزيد» after «حاسبة الزكاة» and in `SEARCH_PLACES`.
- Both screens say «نصيبه، نصيبها، نصيبهما، نصيبهم، نصيبهن» and «لكل واحد / واحدة» to agree with the heir.
- `rasul.json`, `qulub.json`, `shaytan.json` and `did_you_know.json` are byte-identical to `assets/data`. `DATA_VERSION` is 3, so phones that kept the old copies fetch them again.
- `src/data/channels.ts` has the same 337 channels as `assets/data/channels.json` (`scratchpad/cmpch.js`: 0 differences).
- `public/data/extra_reciters.json` is byte-identical to the app's.
- `APP_VERSION` is 1.46.0.

## New in v1.45.0 (app and web): «يوم القيامة في القرآن», «آيات الكون في القرآن», «موضوعات القرآن» (every ayat book in one list), 10 more «هل تعلم؟» facts, 17 more channels (one taken out), 6 more reciters and 6 more riwayat (three duplicate sets taken out)

- **«يوم القيامة في القرآن»** (/qiyama, `assets/data/qiyama.json`, `qiyamaBook`): 90 places in 8 groups.
  - The groups: أسماؤه وقربه 11 (القارعة، الحاقة، الطامة الكبرى، الغاشية، الواقعة، الآزفة…), أهواله وتبدّل الكون 14, النفخ والبعث والحشر 12, الحساب والميزان والصحف 16, أحوال الناس يومئذ 14, ما يقولون يومئذ 8, العدل والشفاعة 6, الاستعداد له 9.
  - Banner: «وأن الساعة آتية لا ريب فيها وأن الله يبعث من في القبور» (22:7). The bodies are shortened from Ibn Kathir and as-Sa'di. They cite al-Bukhari 660, 4712, 4740, 4812, 4935, 4938, 5050, 6406 and 6505, each checked on the hadith server.
  - The ayat already in other books are left out, among them 101:4, 79:40–44, 88:6–7, 7:187, 33:63, 81:8–9, 84:6–8, 99:7–8, 22:1–2, 20:105–107, 75:22–23, 69:17, 69:20–24, 57:12 and 3:185.
- **«آيات الكون في القرآن»** (/kawn, `assets/data/kawn.json`, `kawnBook`): 62 places in 8 groups.
  - The groups: السماء وبناؤها 10, الشمس والقمر والنجوم 8, الليل والنهار 7, الأرض والجبال 8, الماء والبحار 8, الرياح والسحاب والمطر 8, الإنسان آية 8, دعوة إلى التفكر 5.
  - Banner: «سنريهم آياتنا في الآفاق وفي أنفسهم حتى يتبين لهم أنه الحق» (41:53). The bodies are shortened from Ibn Kathir and as-Sa'di. They cite al-Bukhari 1032, 1038, 1042, 3205, 3208, 4569, 4802 and 4829, each checked on the hadith server.
  - The bodies give the ayat's meaning as the tafsir books do; nothing claims a scientific discovery for an ayah.
  - The ayat already in other books are left out, among them 13:4, 50:9–11, 88:17–20, 36:39, 6:95, 6:99, 16:10–11, 37:6–10, 55:6, 41:37, 67:19, 2:22, 24:40, 16:66–69 and 30:21.
- No ayah of the two new books is in any other book, and neither banner ayah is one of its book's items. Tests check both. Both books are in `ayatTopicBooks` (now 16), so each has a quiz, search, read ticks and a place in «اختبار شامل».
- **«موضوعات القرآن»** (/quran-topics, `AyatBooksScreen` in `lib/screens/ayat_topics.dart`): every ayat book in one list. Each row shows the book's icon, how many items it has, how many are read (with a bar), and the quiz's best score; a book whose items are all read shows a tick. The banner counts the books (16), their items (771) and the items read, and opens «اختبار شامل» with its best score. Coming back from a book or the quiz reloads the counts.
- **Quran tab: 36 tiles** (12 full rows): «موضوعات القرآن» before «أمثال القرآن», then «يوم القيامة» and «آيات الكون» after «الجنة في القرآن». «المزيد» has the same three. The search has the three places, and «اختبار موضوعات القرآن» also matches القيامة and الكون.
- **«هل تعلم؟»: 277 (+10)** (q95–q104). Every count is of whole words in `quran.json` (`scratchpad/amthal/c145.js`, `c145b.js`, `c145c.js`), and a test counts them again:
  - «يوم القيامة» 70 times in 30 surahs; «يومئذ» 70 times in 38 surahs.
  - «يوم الدين» 13 times in 11 surahs (three in al-Infitar).
  - «الساعة» (the Hour) 40 times in 23 surahs.
  - «الصور» 10 times in 10 surahs, each time with blowing in it.
  - «موازينه» 6 times in 3 surahs: three «ثقلت» and three «خفت».
  - The seven heavens: «سبع سماوات» 5 times and «السماوات السبع» twice.
  - The sun 33 times in 28 surahs and the moon 27 times in 23 surahs.
  - «برزخ» 3 times (twice between the two seas, once between death and the raising).
  - «لقوم يتفكرون» ends 7 ayat in 6 surahs.
- **Channels: 323 (+17, −1).** Each new feed was fetched again before the merge (status 200, 15 videos, newest under 160 days old):
  - المؤسسات الدينية +7: إذاعة القرآن الكريم من الدوحة، دائرة الشؤون الإسلامية بالشارقة، المسجد الكبير بالكويت، الجمعية الفقهية السعودية (its handle matches its domain)، شبكة السنة النبوية وعلومها، دروس الأوقاف السنية بالبحرين (only the lessons channel: the main one has a donations video)، وزارة الأوقاف القطرية.
  - بالإنجليزية +6: Wahaj Tarin, Abdul Wahab Saleem, Suleiman Hani, Mufti Sulaiman Moola, Fatima Barkatulla, Hatem al-Haj.
  - العلماء والدعاة +2: د. أسامة خياط، الشيخ عبد الرحمن العجلان (an archive of his lessons).
  - القرّاء والتلاوات +1: القارئ حمزة بوديب.
  - للأطفال +1 −1: «أطفالنا - القارئ الصغير» is in. «زاد الحروف» is out: its own video descriptions say its cartoons include music, and it now posts story cartoons, not letters and Quran.
  - Left out: four institutions whose montages nobody listened to (جامع الجزائر، الشؤون الإسلامية بدبي، وزارة الأوقاف الأردنية، كلية أصول الدين); Prophetic Living and Lamppost (qasida links or paid courses, and a contested guest); شعبان عطية (not shown to be his); محمد الفقيه (the weakest pick). The agent's report is in `scratchpad/ch7/`.
- **Reciters: 138 bundled (+6, −1) and 61 attached riwayat (+6, −2); 22,645 files** (`assets/data/extra_reciters.json`, all from the Internet Archive):
  - New: حمزة الجزائري (Warsh), خليل الصغير (Hafs; 110 surahs, because 93, 94, 95 and 97 are the wrong length in every upload), أبو يوسف الخرخاشي (Qalun), نبيل حتيم (Hafs, Shu'ba, Qalun, Hisham, al-Bazzi), طارق محمد المصري (Qalun, Warsh from al-Asbahani, Susi), شايع التميمي (Hafs, Shu'ba, Qalun).
  - More riwayat: مفتاح السلطني gains Hisham, Ibn Wardan and Ibn Jammaz (mp3quran 129). الحسيني العزازي gains a Hafs murattal (mp3quran 11 has only his teaching mushaf; Hafs assumed). حسن صالح gains Warsh from al-Azraq and Susi (mp3quran 286, tied to him through islamweb's catalogue).
  - Replaced: four of يوسف بن نوح's riwayat now have all 114 surahs. Rawh had no 1 and 2. In Susi and al-Duri from Abu Amr, surah 78 was the wrong audio. In al-Duri from al-Kisa'i, surah 3 was cut short; it now comes from the upload of his own site's files.
  - Removed because QuranicAudio already gives the app the same audio: «ختمة الحرم المكي ١٤٤٧هـ» (QA 179), and عبدالرشيد صوفي's Abu al-Harith and Shu'ba (QA 110, 112). All three were added in v1.44.
  - Every one of the 3,059 files the agent checked answered `206 audio/mpeg` with the size archive.org lists. No new set matched a QuranicAudio, mp3quran or bundled set. I fetched the first, middle and last surah of every new or replaced set again: 72 of 72.
  - Left out:
    - أحمد محمد طاهر السوداني: his riwaya rests on one listing, and al-Duri is widely read in Sudan.
    - طارق المصري's Hafs and Shu'ba: 32 kbps.
    - al-Muzaffar's «Warsh»: the same audio as his bundled Qalun.
    - يوسف بن نوح's Idris: mostly his Ishaq.
    - Sufi's Warsh uploads: mixed or partial.
    - Sets that name no riwaya.
    - The agent's report is in `scratchpad/rec8/`.
- Tests: `test/content_v145_test.dart`. `test/content_v144_test.dart` now asks for at least 14 books, not exactly 14, and no longer expects the three sets taken out.
- The hub rows join their facts with «، », because this font draws «·» like the digit «٠».

### The web (sadaqa/, v1.45.0)
- The two books are in `AYAT_BOOKS` (`src/ayat/books.ts`), with routes `app/qiyama.tsx` and `app/kawn.tsx`, item pages and quizzes. They are also in «المزيد» › «موضوعات القرآن», in `SEARCH_PLACES`, and in the per-item search.
- «موضوعات القرآن» is `app/quran-topics.tsx` → `src/ayat/AyatBooksHub.tsx` (the same list, counts and bars as the app; it reloads on focus). «المزيد» › «موضوعات القرآن» starts with «كل الموضوعات», and the Quran tab's second row of shortcuts has «الموضوعات».
- `qiyama.json`, `kawn.json` and `did_you_know.json` are byte-identical to `assets/data`.
- `src/data/channels.ts` has the same 323 channels as `assets/data/channels.json` (`scratchpad/cmpch.js`: 0 differences).
- `public/data/extra_reciters.json` is byte-identical to the app's.
- `APP_VERSION` is 1.45.0.

## New in v1.44.0 (app and web): «الملائكة في القرآن», «سنن الله في القرآن», «الجنة في القرآن», «سنة من سنن الله» on the home screen, share as image on every ayat-book page, «هل تعلم؟» from the Quran tab, 10 more «هل تعلم؟» facts, 17 more channels, 3 more reciters and 7 more riwayat

- **«الملائكة في القرآن»** (/malaika, `assets/data/malaika.json`, `malaikaBook`): 57 places in 7 groups.
  - The groups: خلقهم وعبادتهم 11, أسماؤهم وأعمالهم 13 (جبريل وميكال، الروح الأمين، مالك، ملك الموت، الحفظة والمعقبات، رقيب عتيد، الكرام الكاتبون، خزنة النار، الملأ الأعلى), مع آدم وإبليس 4, مع الأنبياء 5 (ضيف إبراهيم، لوط، زكريا، التابوت), مع المؤمنين 7 (حملة العرش، ليلة القدر، بدر، الإمداد), مع المكذبين 7, في الآخرة 10.
  - Banner: «الله يصطفي من الملائكة رسلا ومن الناس» (22:75). The bodies are shortened from Ibn Kathir and as-Sa'di. They cite al-Bukhari 2, 50, 555, 3207, 3210, 3218, 3220, 3232, 3235, 3236, 3995, 4596, 4800, 4819 and 7501, each checked on the hadith server.
  - The ayat already in other books are left out: 66:6 and 33:56 (nidaa), 81:19 and the oaths of an-Nazi'at, al-Mursalat, adh-Dhariyat and as-Saffat (aqsam), 2:102 and 3:123 (amakin), 2:30 (asila), 66:4, 11:81, 19:16–19 and 3:42–45 (nisaa), 16:49–50 and 7:206 (sajdat).
- **«سنن الله في القرآن»** (/sunan, `assets/data/sunan.json`, `sunanBook`): 61 laws in 6 groups.
  - The groups: سنن لا تتبدل 5, الإيمان والتقوى والبركة 9, الابتلاء والتمحيص 9, النصر والنجاة 13, الجزاء من جنس العمل 14, إمهال الظالمين وأخذهم 11.
  - Banner: «سنة الله التي قد خلت من قبل ولن تجد لسنة الله تبديلا» (48:23). The bodies are shortened from Ibn Kathir and as-Sa'di. They cite al-Bukhari 32, 1410, 1442, 3612, 4563, 4648, 4686, 4720, 4949 and 4962, each checked on the hadith server.
  - The ayat already in other books are left out: 13:11 (malaika), 47:7, 8:29 and 5:54 (nidaa), 39:10 (nidaa_nas), 2:214 (asila), 16:97 (nisaa), 13:17 (amthal).
- **«الجنة في القرآن»** (/jannah, `assets/data/jannah.json`, `jannahBook`): 52 places in 5 groups.
  - The groups: صفة الجنة 12, أعظم النعيم 7 (رضوان الله، النظر إلى وجهه، الزيادة), نعيم أهلها 11, أهلها وأعمالهم 14, ما يقولون فيها 8.
  - Banner: «قل أذلك خير أم جنة الخلد التي وعد المتقون» (25:15). The bodies are shortened from Ibn Kathir and as-Sa'di. They cite al-Bukhari 554, 2790, 3244, 3245, 3250, 3252, 3256, 3982, 4878, 4879, 6548 and 7518, each checked on the hadith server.
- No ayah of the three new books is in any other book, and no banner ayah is one of its book's items. Tests check both. The three books are in `ayatTopicBooks` (now 14), so each has a quiz, search, read ticks and a place in «اختبار شامل».
- **«سنة من سنن الله في القرآن»** on the home screen, under «وصية اليوم»: one law of «سنن الله» a day, all 61 before any repeats; a tap opens its page.
  - The «وصية اليوم» card became `TopicOfDayCard` (`lib/widgets/daily_cards.dart`), which any ayat book can use.
  - `topicOfDay(n, day, step)` uses step 7 for «وصية اليوم» and 11 for «سنن الله», so the two cards never move in step. `wasiyyaOfDay` keeps its v1.43 days.
- **Share as image on every ayat-book page** (all 14 books): a «مشاركة كصورة» button beside «نسخ» shares the ayat (Quran font, with the reference), and one beside the meaning's heading shares the meaning (with the book's name and the reference). It opens the same card designer as the rest of the app.
  - The web card now scales a long passage down until it fits, as the app's card already did (`FittedBox`): five long ayat fit the square card.
- **Quran tab: 33 tiles** (11 full rows): «الملائكة في القرآن», «سنن الله», «الجنة في القرآن», «هل تعلم؟», «قصص الأنبياء» (after «قصص القرآن») and «الرقية الشرعية» (after «أدعية القرآن»).
  - «هل تعلم؟» opens on the «القرآن الكريم» section (`DidYouKnowScreen(category: 'quran')`).
  - «المزيد» lists the three books. The search has the three places, and «اختبار موضوعات القرآن» also matches الملائكة, السنن and الجنة.
- **«هل تعلم؟»: 267 (+10)** (q85–q94). Every count is of whole words in `quran.json` (`scratchpad/amthal/c144.js`, `c144b.js`):
  - جبريل by name 3 times (2:97, 2:98, 66:4); ميكال once (2:98); مالك once (43:77).
  - «روح القدس» 4 times (2:87, 2:253, 5:110, 16:102).
  - «أجنحة» once, in 35:1.
  - «سنة الله» 8 times in 4 surahs; «لن تجد لسنة الله تبديلا» 3 times.
  - «ومن يتق الله» 3 times, all in at-Talaq (65:2, 4, 5).
  - «استغفروا ربكم» 4 times (11:3, 11:52, 11:90, 71:10).
  - «حسبنا الله» twice (3:173, 9:59); «سنن» twice (3:137, 4:26).
- **Channels: 307 (+17).** Each feed was fetched again before the merge (status 200, 15 videos, newest under 200 days old):
  - العلماء والدعاة +4: أ.د. سامي الصقير، د. عبد الحكيم العجلان، أ.د. عبد المحسن المطيري، دروس الفقه الشافعي (listed under its own name: nothing shows it is the iftaa department's channel).
  - القرّاء والتلاوات +4: أئمة المسجد الحرام، أئمة المسجد النبوي (the imams' official accounts), الشيخ عبد الله القرافي، الشيخ فارس عنتر.
  - المؤسسات الدينية +4: دروس المسجد الحرام، دروس المسجد النبوي، إذاعة الزيتونة للقرآن الكريم، إذاعة القرآن الكريم من الشارقة.
  - للأطفال +1: تحفيظ الأطفال مع فارس عنتر.
  - بالإنجليزية +4: Majed Mahmoud, Saad Tasleem, Yasmin Mogahed, Dunia Shuaib.
  - Left out: 5 that the search marked doubtful, one with a public controversy, and المقارئ القرآنية (it asks for donations). Yasmin Mogahed's own website now redirects elsewhere, so only her channel is listed and nothing links to the site.
- **Reciters: 133 bundled (+3) and 57 attached riwayat (+2); 20,718 files** (`assets/data/extra_reciters.json`, all from the Internet Archive):
  - New: عبد الكريم الدغوش (Morocco; not mp3quran's يوسف الدغوش) in Warsh and Hafs, 114 each; «ختمة الحرم المكي ١٤٤٧هـ» and «ختمة المسجد النبوي ١٤٤٥هـ», the imams' full Taraweeh khatmas (Hafs assumed, as in Haram prayers).
  - More riwayat: عبدالرشيد صوفي gains Abu al-Harith and Shu'ba (attached to mp3quran 64); the bundled إبراهيم القرجاوي gains Hafs, Susi, Ruways, Ibn Wardan (113) and Ibn Jammaz, beside his Rawh.
  - Replaced: six of يوسف بن نوح's riwayat (Qalun, Khallad, Ibn Wardan, Qunbul, Ibn Dhakwan, Abu al-Harith) now come from uploads without the spoken intro and with al-Fatiha and al-Baqara, so each has 114 surahs (Qalun's 38–41 are 320 kbps, as before). Saber Abdulhakam's Susi was mostly his Hafs (byte for byte mp3quran's Hafs from surah 23 on), so it now comes from a set tagged «برواية السوسي».
  - Put right: محمد الكنتاوي's set is Warsh, not Hafs (the same audio as eight uploads titled Warsh). al-Karaani's 85-surah «Hafs» set was his Warsh again, so it is gone and his TvQuran Warsh stays.
  - Every one of the 2,047 new files answered `206 audio/mpeg` with the size archive.org lists, 64–195 kbps, length within 0.6–1.6× the set's median. I fetched the first, middle and last surah of every set again (54 of 54) and played al-Fatiha by الدغوش on the web.
  - Left out: فاتح سيفيراجيتش (a 2021 abuse investigation was reported), Nabawi 1447 (it includes صالح المغامسي), sets under 100 surahs, Turkish reciters who also perform music, nasheed singers, and political figures. The agent's report is in `scratchpad/rec7/`.
- Tests: `test/content_v144_test.dart`.

### The web (sadaqa/, v1.44.0)
- The three books are in `AYAT_BOOKS` (`src/ayat/books.ts`), with routes `app/malaika.tsx`, `app/sunan.tsx` and `app/jannah.tsx`, item pages and quizzes. They are also in «المزيد» › «موضوعات القرآن», in `SEARCH_PLACES`, and in the per-item search.
- `src/ayat/AyatTopicPage.tsx` has the two share buttons (`SectionHead` in `src/stories/ui.tsx` takes an optional `end` button). `src/components/ShareCard.tsx` fits long text.
- «موضوعات القرآن» has «هل تعلم؟ عن القرآن» → `/did-you-know?c=quran`, which starts on the Quran section.
- The home screen has `SunnahOfDayCard` after `WasiyyaOfDayCard`. Both use `TopicOfDayCard` in `src/daily/WasiyyaOfDayCard.tsx` with the app's formula, so the app and the site show the same law on the same day.
- `public/data/extra_reciters.json` is byte-identical to the app's.
- `src/data/channels.ts` has the same 307 channels as `assets/data/channels.json` (`scratchpad/cmpch.js`: 0 differences).
- `APP_VERSION` is 1.44.0. `malaika.json`, `sunan.json`, `jannah.json` and `did_you_know.json` are byte-identical to `assets/data`.

## New in v1.43.0 (app and web): «أسئلة في القرآن», «وصايا القرآن», «نساء في القرآن», «وصية اليوم», 10 more reciters and 15 more riwayat, 20 more channels, 13 more «هل تعلم؟» facts

- **«أسئلة في القرآن»** (/asila, `assets/data/asila.json`, `asilaBook`): 43 questions in 5 groups.
  - The groups: أسئلة الصحابة (the «يسألونك… قل» and «يستفتونك» ayat, and «وإذا سألك عبادي عني»), الساعة والبعث, سألوا ربهم, في قصص الأنبياء, أسئلة للتفكر.
  - Banner: «فاسألوا أهل الذكر إن كنتم لا تعلمون» (16:43). The bodies are shortened from Ibn Kathir and as-Sa'di. They cite al-Bukhari 125, 1803, 3688, 4605 and 4854, each checked on the hadith server.
  - 2:259 and 2:260 are in «حيوانات في القرآن», so they are left out.
- **«وصايا القرآن»** (/wasaya, `assets/data/wasaya.json`, `wasayaBook`): 44 commandments in 6 groups.
  - The groups: وصايا سورة الإسراء 9 (17:22–38), الوصايا العشر 3 (6:151–153), وصايا لقمان لابنه 4, صفات عباد الرحمن 6 (25:63–74), صفات المفلحين 6 (23:1–11, 70:22–35), أخلاق وآداب 16.
  - Banner: «إن هذا القرآن يهدي للتي هي أقوم» (17:9). The bodies are shortened from Ibn Kathir and as-Sa'di. They cite al-Bukhari 2790, 3360, 4642, 4643, 4761 and 6114, each checked on the hadith server.
  - The ayat already in other books are left out: 31:16, 4:135, 5:8, 9:119, 33:70, al-'Asr and 4:29.
- **«نساء في القرآن»** (/nisaa, `assets/data/nisaa.json`, `nisaaBook`): 42 places in 5 groups.
  - The groups: مريم وآل عمران 6, أمهات الأنبياء وزوجاتهم 8, في قصص القرآن 9 (امرأة العزيز، ملكة سبأ، ابنتا صاحب مدين، امرأة لوط), في السيرة النبوية 8 (المجادلة، التخيير، الإفك، المبايعة…), تكريم وحقوق 11.
  - Banner: «للرجال نصيب مما اكتسبوا وللنساء نصيب مما اكتسبن» (4:32). The bodies are shortened from Ibn Kathir and as-Sa'di. They cite al-Bukhari 4750, 4785, 4891 and 4913, each checked on the hadith server, and the mu'allaq of Aisha on 58:1 from Kitab at-Tawhid.
  - The ayat already in other books are left out: 3:40 and 3:47 (asila), 19:23–26 (nabat), 66:10–12 (amthal), 27:20–22 (hayawan), 27:25–26 (sajdat), 33:53, 24:21, 60:10 and 4:19 (nidaa), 4:1 (nidaa_nas), 4:127 (asila).
- No ayah of the three new books is in any other book. A test checks this. All three are in `ayatTopicBooks`, so each has a quiz, search, read ticks and a place in «اختبار شامل».
- **Quran tab: 27 tiles** (9 full rows), and «المزيد» lists all three books. The search has the three places, and «اختبار موضوعات القرآن» also matches الأسئلة, الوصايا and النساء.
- **«وصية اليوم من القرآن»**: a new home card under «هل تعلم؟». It shows one item of «وصايا القرآن» each day and opens that item's page.
  - The item is `wasiyyaOfDay(n, day)`, which is `(dayOfYear + year × 7) % n`. Both the app (`lib/widgets/daily_cards.dart`) and the web (`src/daily/WasiyyaOfDayCard.tsx`) use it, so both show the same commandment.
  - A test checks that 44 days in a row show 44 different items.
- **«هل تعلم؟»: 257 (+13)** (q72–q84). Every count is of whole words in `quran.json` (`scratchpad/amthal/count143.js`):
  - «يسألونك» 15 times, 7 of them in al-Baqara. 13 are answered with «قل», and the mountains question with «فقل».
  - «يستفتونك» twice, both in an-Nisa.
  - «ذلكم وصاكم به» 3 times, in 6:151–153.
  - «أفٍّ» 3 times.
  - The name لقمان twice, and his «يا بُنيّ» 3 times (31:13, 16, 17).
  - The eight «الذين» traits of عباد الرحمن.
  - «قد أفلح» 3 times.
  - مريم 34 times in 12 surahs, the only woman named in the Quran.
  - «امرأت» with an open taa 7 times, each time with the husband's name.
  - Every one of al-Mujadila's 22 ayat has the name «الله».
  - al-Mujadila came down about Khawla bint Tha'laba.
  - 33:35 names ten traits of men and women together.
- **Reciters: 130 bundled (+10), and 55 riwayat attached to mp3quran reciters (+15)**: 2,956 files, all from the Internet Archive, in `assets/data/extra_reciters.json`.
  - **New reciters:**
    - فاتح تشولاك (Hafs).
    - Warsh: عبد الحميد احساين (113 surahs), آدم بوصخرة (113), سليمان ولد الرباني (113).
    - Qalun: محمد علي فضيل, and the Mauritanians عبد الرحمن ولد عبد القادر, سالم ولد محمد الأمين and شيخنا ولد سيد الحاج (32–34 kbps).
    - يحفظ الشنقيطي (Hafs).
    - محمد عوض الحرباوي (Hafs, and ad-Duri 'an al-Kisa'i in 113 surahs).
  - **New riwayat for mp3quran reciters:**
    - مفتاح السلطني: al-Bazzi, Abu al-Harith, Ruways and Rawh.
    - صابر عبدالحكم: Warsh and al-Bazzi.
    - العفاسي: Ibn Dhakwan.
    - القزابري: Qalun.
    - يوسف بن نوح: Hisham (now 19 riwayat).
    - Hafs for كشيدان, الشيمي (113), الدوكالي and مصطفى غربي.
    - كميني: as-Susi.
    - موسى بلال: Warsh.
  - **How they were checked:**
    - An agent range-checked all 3,298 files (`scratchpad/rec6/`): each answered 206 audio/mpeg with the size archive.org lists, at 24–200 kbps, and with a length 0.6–1.6× the median. Seven files that failed were dropped.
    - I range-checked the first, middle and last surah of every kept set again: 78 of 78 OK.
    - None of the new names is on the live mp3quran list (244), and every attached riwaya is new for its reciter.
  - **Left out:**
    - إسماعيل منك: a preacher barred from some countries, and his riwaya is assumed.
    - The two «حسن صالح» sets: they can't be proven to be mp3quran 286.
  - The v1.41 test now expects at least 19 riwayat for يوسف بن نوح.
- **Lesson channels: 290 (+20)** in `assets/data/channels.json` and the web `src/data/channels.ts` (the same 290, in the same order).
  - العلماء والدعاة 4: عويض العطوي، إبراهيم الرحيلي، محمد حسن عبد الغفار، وليد بسيوني.
  - القرّاء 8: بيشه وا قادر الكردي، عمر هشام العربي، حاتم فريد الواعر، أحمد الشلبي، محمد عبد العزيز حصّان، فهد واصل المطيري، ياسر الفيلكاوي، إسماعيل القاضي.
  - المؤسسات 6: مركز الأزهر العالمي للفتوى، هيئة كبار العلماء بالأزهر، إسلام ويب، دار الحديث الحسنية، مجمع الفقه الإسلامي الدولي، جائزة دبي الدولية للقرآن.
  - English 2: Abdullah Oduro, Al-Salam Institute (Akram Nadwi).
  - **How they were checked:**
    - An agent proposed 29 (`scratchpad/ch5/`). Each is official or the person's own channel, with a site linking back where one exists.
    - I fetched all 20 feeds again: each answered 200 with 15 entries, and each feed title is the owner's.
  - **Left out:**
    - Zakir Naik (controversial).
    - Abdullah al-Sulami (his last upload was 706 days ago).
    - Ahmad al-Khalil (his site didn't answer, so the channel isn't confirmed).
    - Abbas Shouman and Nazim al-Misbah (small, or mostly old videos).
    - Zaghloul al-Naggar (run by a media company, with a political title).
    - القاعدة النورانية (its newest videos are course news).
    - عبد الله الخلف (titles such as «لفتح الأبواب المغلقة»).
    - جاسم المطوع (the title «انجاب طفل خير من عبادة ١٠٠ سنة»).
- Tests: `test/content_v143_test.dart`.

### The web (sadaqa/, v1.43.0)
- The three books are in `AYAT_BOOKS` (`src/ayat/books.ts`), with routes `app/asila.tsx`, `app/wasaya.tsx` and `app/nisaa.tsx`, item pages and quizzes. They are also in «المزيد» › «موضوعات القرآن», in `SEARCH_PLACES`, and in the per-item search.
- The «وصية اليوم» card is on the home.
- `src/data/channels.ts` has the same 290 channels as the app.
- `APP_VERSION` is 1.43.0. `asila.json`, `wasaya.json`, `nisaa.json`, `did_you_know.json` and `extra_reciters.json` are byte-identical to `assets/data`.

## New in v1.42.0 (app and web): «نباتات وثمار في القرآن», «أقسام القرآن», 18 more reciters, 6 more «هل تعلم؟» facts; the web catches up with v1.36–v1.42

- **«نباتات وثمار في القرآن»** (/nabat, `assets/data/nabat.json`, `nabatBook`): 35 places in 6 groups.
  - The groups: أشجار وثمار بأسمائها 8, زروع وبقول وحبوب 4, آيات الإنبات 8, في القصص والسيرة 6, في الجنة والنار 6, ألفاظ وتشبيهات من النخلة 3.
  - Banner: «فلينظر الإنسان إلى طعامه» (80:24). The bodies are shortened from Ibn Kathir and as-Sa'di. The سدرة المنتهى item quotes al-Bukhari 3207, checked on the hadith server.
  - It leaves out the ayat already in «أمثال القرآن» (2:261, 2:265–266, 10:24, 14:24, 18:32, 18:45, 24:35, 48:29, 57:20). 22:5 is in «نداءات للناس», so «اهتزت وربت» uses 41:39.
- **«أقسام القرآن»** (/aqsam, `assets/data/aqsam.json`, `aqsamBook`): 35 oaths in 7 groups.
  - The groups: بالله سبحانه 7, بالقرآن 4, في شأن النبي ﷺ 5, بالملائكة والرياح 4, بالسماء والكواكب 7, بالأزمان 3, بالأماكن والنفس 5.
  - Each says what is sworn by and what the oath affirms. The intro cites al-Bukhari 2679 (من كان حالفًا فليحلف بالله أو ليصمت), and «والطور» cites al-Bukhari 3207 (البيت المعمور). Both were checked on the hadith server.
  - Al-'Adiyat (in «حيوانات») and at-Tin (in «نباتات») are left out, so no ayah is in two of the new books. A test checks this.
- Both books are in `ayatTopicBooks`, so they have a quiz, search, read ticks and a place in «اختبار شامل».
- **Quran tab: 24 tiles** (8 full rows): «نباتات وثمار», «أقسام القرآن» and «إحصائيات القراءة» were added. «المزيد» has the two books, and the search places have both.
- **«هل تعلم؟»: 244 (+6)** (q66–q71), on plants and oaths. The counts are whole words in `quran.json`: النخل 20 times (النخل/النخيل/النخلة), الرمان 3, التين once, «لا أقسم» 8. q69 quotes Ibn Abbas on «لعمرك» (Ibn Kathir) and q70 the three ayat on swearing by the Lord about the Resurrection (Ibn Kathir on 64:7).
- **Reciters: 120 bundled (+18, 564 files)**, all from the Internet Archive (`assets/data/extra_reciters.json`):
  - 17 classic Egyptian mujawwad reciters as selections («مختارات», `partial`, a `files` map): علي محمود 8 surahs, عبد الفتاح الشعشاعي 42, إبراهيم الشعشاعي 27, محمد الصيفي 25, أحمد سليمان السعدني 22, عبد الرحمن الدروي 12, عبد العاطي ناصف 20, محمود البيجرمي 29, هاشم هيبة 25, السعيد عبد الصمد الزناتي 27, فرج الله الشاذلي 27, شكري البرعي 15, محمد عمران 31, حمدي الزامل 48, محمد أحمد شبيب 35, السيد سعيد 35, محمود صديق المنشاوي 22.
  - One full murattal: the Iraqi الحافظ خليل إسماعيل, 114 surahs (Hafs assumed: no upload prints the riwaya, but every one calls it his المصحف المرتل).
  - The agent mapped a file to a surah only when its title names exactly one surah, and dropped files over 1.3× the median length of five complete mujawwad readings (424 dropped). Every one of the 564 files answered `206 audio/mpeg` with the size archive.org lists. I range-checked the first, middle and last surah of each again, and compared the names with the live mp3quran list and the bundled ones: none is already in the app.
  - Left out: «محمد سلامة» (the upload doesn't say which one), and sons with names like their fathers'. The agent's report, with every dropped file, is in `scratchpad/rec5/`.
- Buttons: `AppButton` without an icon now keeps its name on one line too (cut with …), like the icon path already did. «اجعله القارئ الافتراضي» wrapped on a reciter's screen; it is now «اجعله افتراضيًا» with a star.
- Tests: `test/content_v142_test.dart`.

### The web (sadaqa/, v1.42.0 on https://sadaqa-zeta.vercel.app)
The web was at v1.33; it now has everything added in v1.36–v1.42. Three agents ported it with separate files; I wired the shared files.
- **Ayat books** (`src/ayat/`, one config array `AYAT_BOOKS`): أمثال، أماكن، نداءات المؤمنين، نداءات للناس، سجدات التلاوة، حيوانات، نباتات وثمار، أقسام القرآن. Each has its list (/amthal…), item pages with prev/next (`/ayat/<book>/<id>`), a quiz (`/ayat/<book>/quiz`), read ticks and the juz filter; «اختبار شامل» is /ayat-quiz. Ayah text always comes from `src/mushaf.ts`. Store keys are the Flutter ones.
- **المتشابهات اللفظية** (/mutashabihat, quiz) and **أحكام التجويد** (/tajweed, lessons, quiz).
- **الشمائل المحمدية** (/shamail), **قصص من السنة** (/sunnah-stories, a button to the hadith in al-Bukhari), **هل تعلم؟** (/did-you-know, 244 facts), **أوقات الفضل اليوم** (/blessed-times), **الجديد في غَرْس** (/whats-new).
- **Home**: «جديد في غَرْس 1.42.0» (8 chips), «وقت مبارك الآن», «اكتشف اليوم» (name of the day, did you know?), «دعاء اليوم», «عمل اليوم بأجر عظيم».
- **Data synced with the app**: channels 148 → 270, advice 134 → 199 (22 topics), ayah of the day 267 → 366, «أذكار الاستيقاظ» 1 → 4. `DATA_VERSION` 2. Every shared `public/data/*.json` is byte-identical to `assets/data`.
- **Reciters**: the bundled 120 reciters and the 40 attached riwayat, with Flutter's merge (`src/reciters.ts`), per-surah `files`, «(مختارات)», the source line, and the default-reciter guard.
- **Wiring**: «المزيد» has a «موضوعات القرآن» group (11 tiles) and 5 more tiles; search has 16 more places, every ayat-book item and tajweed lesson, the shamail chapters, the sunnah stories, and a «هل تعلم؟» group; About credits archive.org, TvQuran, Wikisource and Mohamed Ahmed Hassan's site; `APP_VERSION` 1.42.0. The web `Button` keeps one line as well.
- **About** (app and web, build 53): the «المصادر والتراخيص» list was removed at the user's request, and the screen is now «عن التطبيق» in «المزيد», the settings and the search. Sources stay credited where their content is shown: OpenITI under the library, OpenStreetMap (ODbL) under the mosques list, hadith-api and Open-Hadith-Data in the hadith screens, «المصدر: …» on each recitation. The «تراخيص المكتبات البرمجية» button (open-source licences) stays.
- **«الجديد في غَرْس» removed for good** (app and web, build 53), at the user's request: the /whats-new screen and `changelog.json`, the «جديد في غَرْس» card on the home, its «المزيد» row, the About button and the search place. Don't bring back a what's-new screen, changelog or new-version card; a release only bumps the version.
- Not ported: iqama per prayer (the web has one value), and /adhan, /muezzins and the alert screens, which are phone-only; their changelog lines don't open on the web.

## New in v1.41.0 (Flutter only): «الجديد في غَرْس», «حيوانات في القرآن», «اختبار شامل», 20 more reciters and 36 more riwayat, 31 more channels, 6 more «هل تعلم؟» facts

- **«الجديد في غَرْس»** (/whats-new, `lib/screens/changelog.dart`, `assets/data/changelog.json`): every version since the app became غَرْس (v1.33.0), newest first.
  - Each version shows its title, number, date («٨ ديسمبر ٢٠٢٦») and number of additions. The current one is marked «الحالي» and open; older ones fold.
  - A line with a `route` opens that place (`routeFor`).
  - Reached from a «كل الجديد في غَرْس» link on the WhatsNew card, a row in «المزيد» (next to the settings and «عن التطبيق»), a button in «عن التطبيق», and the search places.
  - **Each release adds its entry at the top.** A test checks that the first entry is `appVersion`, the order, the dates, and that every route opens.
- **«حيوانات في القرآن»** (/hayawan, `assets/data/hayawan.json`, `hayawanBook`): 33 places in 4 groups.
  - Groups: سور بأسماء حيوانات 6 (البقرة, الأنعام, النحل, النمل, العنكبوت, الفيل), في قصص الأنبياء 15, أمثال وتشبيهات 6, آيات ونِعَم 6.
  - Same engine and checks as the other ayat books: `w` is checked against the mushaf with `mutashKey`. Meanings are shortened from Ibn Kathir and as-Sa'di. Where the tafsir differs (العاديات, قسورة), the text says so. Banner: al-Jathiya 4.
- **«اختبار شامل»** (/ayat-quiz, `AllTopicsQuizScreen`): the book quiz over all six books at once (`allTopicItems`).
  - A group keeps its book in its id, so look-alike titles still come from one book. The best score is in Store `allTopicsQuizBest`.
- **Quran tab**: 21 tiles (7 full rows): «حيوانات في القرآن», «اختبار شامل» and «أدعية القرآن» were added. «المزيد» has the first two.
- **Reciters: 102 bundled (+20, 23 recitations)**, all from the Internet Archive (`assets/data/extra_reciters.json`):
  - Egyptian radio reciters: عبد العزيز عكاشة, محمود الخشت, محمد أحمد بسيوني, محمد الهلباوي, عنتر مسلم, عبد الباسط هاشم; and عبد الحكيم عبد اللطيف (Shu'ba).
  - Rare riwayat: كامل الفشني (Khalaf 'an Hamza, and Hafs), مجدي البلتاجي (Ibn Dhakwan), حسين خطاب (as-Susi).
  - Syria and Lebanon: عبد العزيز عيون السود, محمد صلاح الدين كبارة.
  - Haram imams, from prayer recordings, whole surahs only: أسامة خياط (11), صالح بن حميد (12), فيصل غزاوي (9).
  - Maghreb: عبد العلي أعنون (Warsh from al-Azraq and from al-Asbahani), رشيد بلعشية, رياض الجزائري (Hafs and Warsh), منير المظفر and عثمان الأنداري (Qalun).
- **`attach`: 40 (+36)** recitations in other riwayat for 12 mp3quran reciters:
  - يوسف بن نوح gets 16 more: 18 recitations in all, with his Hafs and the v1.40 ad-Duri. مفتاح السلطني gets 6.
  - Shu'ba for الكلباني, ياسر القرشي, محمود الشيمي and فؤاد الخامري; Qalun and Warsh (51–114 only) for المعصراوي; Qunbul and as-Susi for صابر عبدالحكم; Warsh and as-Susi for الطرابلسي; Qalun and ad-Duri for محمد عبدالكريم; ad-Duri 'an al-Kisa'i for عبدالرشيد صوفي; Ibn Wardan for أحمد خليل شاهين.
  - An attached recitation can now have a `files` map like a bundled one: `_bundled()` in `lib/services/reciters.dart` reads both.
- **Checks on the reciters:**
  - The agent dropped every file whose duration does not fit its surah (cut, merged or mislabelled), and range-checked the rest.
  - I HEAD-checked the first, middle and last surah of all 59 recitations: all answered.
  - 32 of Yusuf bin Nuh's Qunbul files are byte-identical to his al-Bazzi ones. The two riwayat read those surahs alike, so it looks like reuse.
- **Channels: 270 (+31)**, each re-checked on its YouTube feed. 4 of the agent's 35 were left out (unofficial uploads, percussion, polemics).
- About credits the Haram imams, the Maghrebi reciters and the other riwayat under archive.org.
- **«هل تعلم؟»: 238 (+6)** on animals in the Quran (q60–q65). Each «only once» or «three times» count was checked against `quran.json`.
- The «جديد» icon is `auto_awesome` (the `new_releases` badge looked like a warning).
- Tests: `test/content_v141_test.dart`.

## New in v1.40.0 (Flutter only): «نداءات للناس», a quiz in every ayat book, 17 more reciters, ad-Duri for four mp3quran reciters, 8 more muezzins, 7 more «هل تعلم؟» facts

- **«نداءات للناس»** (/nidaa-nas, `assets/data/nidaa_nas.json`, `nasBook`): 44 calls in 5 groups, counted as whole words from `quran.json`.
  - The groups: «يا أيها الناس» 20, «يا بني آدم» 5, «يا أيها الإنسان» 2, «يا أهل الكتاب» 12, «يا عبادي/يا عباد» 5.
  - Each group is in mushaf order, and a test re-counts every group from the mushaf. Whole words matter: «أمانيّ أهل الكتاب» (4:123) is not a call.
  - «معنى النداء» is shortened from Ibn Kathir and as-Sa'di. It says when the call is the Prophet's ﷺ («قل يا أيها الناس») or Sulayman's (27:16). Banner: Saba 28.
  - Tiles: the Quran tab (18 tiles) and «المزيد». It is also in the search places and the universal search (via `ayatTopicBooks`).
- **«اختبر نفسك» in every ayat book** (`AyatQuizScreen`, `topicQuestions` in `ayat_topics.dart`): a gold button in the banner, with the best score (Store `<readKey>QuizBest`).
  - Ten questions on ten different items. Each one asks either for the surah of the ayat shown, or for the title that fits the meaning shown.
  - Wrong surahs come from the book's other surahs first. Wrong titles come from the same group first, so they look alike.
  - Each choice stays on one line (scaled down, never wrapped). After an answer, the item's title and reference show.
- **Reciters:**
  - `extra_reciters.json` has 82 reciters (+17) and 103 recitations. Among them, محمد كريم راجح and أحمد الحداد each have 9 riwayat.
  - Three surahs of every recitation answered 200. فضل حسن عباس was left out because his identity rests on an assumption.
  - **ad-Duri 'an Abi 'Amr** for four reciters mp3quran has only in Hafs: الجهني (62), يوسف بن نوح (193), موسى بلال (161) and أحمد خليل شاهين (256). The files are on the Internet Archive.
    - They are listed under `attach` in the same file and read by `attachedRecitations()`.
    - `attachRecitations` adds each one to its mp3quran reciter by id, or by name if the id changed. It skips a riwaya the reciter already has, and when offline it shows the recitation as a reciter of its own.
- **Muezzins: 110 (+8)**, from Algeria, Yemen, Qatar, Hail and Saudi Arabia. Every file answered 200 audio/mpeg at its expected size.
  - Left out: سلمان العتيبي (his only label is a file name in a mixed upload) and محمد طه الجنيد (his country is a guess).
- **«هل تعلم؟»: 232 (+7)**, on the calls and the sajdas. Each count was checked against `quran.json`.
- The «السؤال التالي» arrow in the «المتشابهات» and «التجويد» quizzes pointed back; it now points forward (`arrow_forward_rounded`), like the other quizzes.
- Tests: `test/content_v140_test.dart`.

## New in v1.39.0 (Flutter only): «أمثال القرآن», «أماكن في القرآن», «نداءات المؤمنين», «سجدات التلاوة», 21 more muezzins, 27 more channels, 14 more «هل تعلم؟» facts

- **Four books of ayat on one screen**, `lib/screens/ayat_topics.dart`: `AyatTopicsScreen(book:)` with `amthalBook`, `amakinBook`, `nidaaBook` or `sajdatBook` (all four are in `ayatTopicBooks`, which the search walks). A book with no groups shows no chips.
  - **«أمثال القرآن»** (/amthal) and **«أماكن في القرآن»** (/amakin), described below.
  - **«نداءات المؤمنين»** (/nidaa, `assets/data/nidaa.json`): all 89 places that say «يا أيها الذين آمنوا». They were counted from `quran.json` and are listed in mushaf order; a test checks the list against the mushaf.
    - 8 groups: الإيمان والطاعة 14, التقوى والتوبة 10, العبادات والذكر 12, الأموال والطيبات 12, الأخلاق والآداب 16, الأسرة والأحكام 7, الجهاد والثبات 10, الولاء والبراء 8.
    - «ما يطلبه النداء» gives one or two sentences from Ibn Kathir and as-Sa'di. Banner: al-Anfal 24.
  - **«سجدات التلاوة»** (/sajdat, `assets/data/sajdat.json`): the 15 ayat marked ۩ in the mushaf. Each item ends at the marked ayah; a test checks them against `quran.json`'s `sajdas`.
    - Each has «معنى الآية». Some add a «فائدة» with a hadith checked on the hadith server:
      - the dua «سجد وجهي للذي خلقه…»: at-Tirmidhi 580;
      - al-Bukhari 891 (السجدة on Friday fajr), 1069 (ص), 1071 (النجم), 766 (الانشقاق).
    - The second sajda of al-Hajj has a note on the fiqh difference.
    - The intro cites al-Bukhari 1075 (he prostrated, and they with him) and 1077 (عمر: no sin on whoever does not).
  - Tiles: the Quran tab has «أمثال القرآن», «أماكن في القرآن», «نداءات المؤمنين» and «سجدات التلاوة» (17 tiles). «المزيد» (القرآن الكريم) has all four. All four are in the search places.
- **The first two books in detail:**
  - Data: `assets/data/amthal.json` and `assets/data/amakin.json`. Each item gives its ayat as `[surah, from, to]`, so the ayat text is always taken from the bundled mushaf. `w` is the words the item is about, as the mushaf writes them. The tests check that those ayat hold those words (compared with `mutashKey`).
  - 40 parables in 7 groups: النفاق 3, الهدى والضلال 5, التوحيد والشرك 9, الإنفاق والأعمال 7, الدنيا والآخرة 4, القرآن والعلم 4, نماذج وأخلاق 8. Each has «معنى المثل» and «الفائدة», shortened from at-Tabari, Ibn Kathir and as-Sa'di.
  - 29 places in 5 groups: المشاعر والمساجد 7, مدن وبلدان 7, ديار الأمم 8, جبال وأودية 5, غزوات ووقائع 2. Each has «عن المكان», from Ibn Kathir, as-Sa'di and the seerah books. Where scholars differ on a place (الكهف, مجمع البحرين, أصحاب الرس), it says so.
  - The list has a search over the title, the text and the ayat themselves, plus group chips. Read items are ticked (Store `amthalRead`, `amakinRead`, `nidaaRead`, `sajdatRead`).
  - An item shows its ayat numbered «﴿n﴾», with copy and «في المصحف (ص N)». Prev/next replaces the page.
  - Each item is also in the universal search, with its body and lesson.
- **«السابق / التالي» buttons, app-wide** (`PrevNextBar` in `lib/widgets/ui.dart`). Long names used to wrap the button onto two lines, e.g. «التالي: إبراهيم وسارة والملك الجبار».
  - Each side now shows a small «السابق» or «التالي» over the neighbour's name, on one line cut with «…», with an arrow. Both sides keep one height.
  - Used in: stories of the prophets, sunnah and Quran (`prophets.dart`; honorifics dropped); الشمائل; أحكام التجويد (which now names the previous lesson too); الأربعون النووية and القدسية (which now name the hadith); and the four ayat books.
- `lib/data/quran_text.dart` (`QuranText`): the ayat text, page and juz maps, loaded once. «المتشابهات» now uses it too (it was a private class there).
- **«هل تعلم؟»:** 225 facts (+14). The 5 parables and 9 places come with their surah and ayah. Each one's wording, and every «only once in the Quran» count, was checked against `quran.json`.
- **Muezzins: 102 (+21).**
  - By region: gulf +6, egypt +4, maghreb +5 (Algeria, Libya, Morocco), sham +1, turkey +1, other +4 (Indonesia, India). Two of them have a fajr recording.
  - Every link was checked on 2026-12-08: 200, `audio/mpeg`, and the size matches `bytes`.
  - Left out:
    - Sabah Fakhri: mainly a singer, and the licence claim is weak.
    - Mehmet Erarabacı: from a CD, possibly with background audio.
    - Adel al-Qudmani: 6.3 min, possibly more than the adhan.
    - "Ustaz Fahmi": named by first name only.
- **Channels: 239 (+27).** Every feed was checked on 2026-12-08: 200, 15 entries, and no id twice.
  - For children +6: المجد للأطفال، عدنان معلم القرآن، أنس للقرآن، One4kids، Super Muslim Kids، Muslim Reminder Kids. All of them say they have no music.
  - In English +9: Huda TV، SeekersGuidance، AlMaghrib، Haifaa Younis، Sajid Umar، Karim AbuZaid، Abdullah Hakim Quick، Yahya Ibrahim، Hussain Kamani.
  - Scholars +7: أحمد القطان، مشاري الخراز، عجيل النشمي، محمد الحمود النجدي، عبد الكريم زيدان، مولود السريري، أمجد قورشة.
  - Reciters +5: بدر التركي، عبد العزيز سحيم، أحمد خضر الطرابلسي، عبد الحميد القريو، عبد الفتاح الشعشاعي.
  - Left out:
    - Political profile: عبد الحي يوسف and علي الصلابي.
    - Owner unconfirmed: Yasmin Mogahed, محمد رشاد الشريف and ونيس.
    - No uploads since February 2025: دورات العلوم الشرعية للأطفال.
    - Few uploads: نافع للأطفال.

## New in v1.38.0 (Flutter only): «المتشابهات اللفظية», «الشمائل المحمدية», 8 more sunnah stories, 3 more reciters, 28 more channels

- **«المتشابهات اللفظية»** (/mutashabihat, `lib/screens/mutashabihat.dart`, `assets/data/mutashabihat.json`). It is in the Quran tab, «المزيد» and the search.
  - 182 groups (440 ayat) of ayat with near-identical wording. They were found from `quran.json` by word-level edit distance on the text without tashkeel: 1 word for ayat up to 5 words, 2 up to 8, 3 up to 14, 4 beyond. The pairs were joined into groups and reviewed by hand.
  - A refrain repeated word for word inside one surah is folded into its first ayah: `[s, a, [again…]]`, shown as «وبلفظها في الآيات …».
  - Each ayah is shown with the words that differ from its closest look-alike marked (LCS over words, `mutashMarks`). It has a mushaf-page button and a «راجعتها» tick (Store `mutashDone`). The list filters by juz and by «لم أراجعها».
  - **«أين الفرق؟»** (`MutashQuizScreen`, `mutashQuestions`): 10 questions on different ayat. One word is hidden; the choices are that word and the words its look-alikes have in its place. After answering, each choice shows where it comes from. The best score is kept in `mutashBest`.
- **«الشمائل المحمدية»** (/shamail, `lib/screens/shamail.dart`, `assets/data/shamail.json`). It is in «المزيد» (العلم والمعرفة) and the search, which indexes each chapter with its hadiths.
  - 68 hadiths in 14 chapters: his looks; his hair; his speech, laugh and walk; food; clothes; sleep; prayer; fasting; humility; mercy; generosity and zuhd; courage and modesty; children; and signs of prophethood.
  - Every quote was checked word for word on the hadith server. The 53 al-Bukhari hadiths were checked by number; the 10 from Muslim and 5 from Abu Dawud and at-Tirmidhi by search, with al-Albani's grading.
  - Muslim numbers are Abdul-Baqi's. Each al-Bukhari hadith opens whole in the reader.
  - «من شمائله ﷺ اليوم» shows a different hadith each day (`shamailOfDay`). Prev/next replaces the chapter page, so it opens at the top. Read chapters are ticked (Store `shamailRead`).
- **8 more sunnah stories (34 in all):**
  - الغلام والساحر والراهب (Muslim 3005)
  - حديث الجساسة (Muslim 2942)
  - أم إسماعيل وماء زمزم (al-Bukhari 3364, with Ibrahim 37)
  - إبراهيم وسارة والملك الجبار (3358)
  - موسى وملك الموت (3407)
  - موسى والحجر الذي فرّ بثوبه (3404, with al-Ahzab 69)
  - سليمان وقول «إن شاء الله» (3424)
  - نبيٌّ ضربه قومه (3477 and 3231)

  The two long Muslim hadiths were checked against their full text on the server (`/api/hadith/muslim/:n`, which uses the server's own numbering), not against the search snippet.
- **Reciters (65 extra):** سعيد القاضي, أحمد الشافعي and حمدي الطاهر from TvQuran, and a Warsh recitation for عبد العزيز الكرعاني. A recitation can now name its own source (`Moshaf.source`, `src` in `extra_reciters.json`), and the listen screen shows it.
- **Channels (212 in all):** 21 more scholars and preachers and 7 more reciters. Every feed returned 15 entries on 2026-12-08. Left out on purpose: stale unofficial archives, one channel whose official status could not be confirmed, and channels with political or sectarian content.
- Tests: `test/content_v138_test.dart`.

## New in v1.37.0 (Flutter only): «أحكام التجويد», «قصص من السنة», 22 more reciters, 25 more muezzins, more content

- **«أحكام التجويد»** (/tajweed, `lib/screens/tajweed.dart`, `assets/data/tajweed.json`). It is in the Quran tab, «المزيد» and the search.
  - 31 lessons in 9 chapters: introduction, noon sakinah and tanween, meem sakinah, ghunnah, the lams, ra, madd, two meeting letters, and stopping and starting.
  - Each lesson has the rule, the lines of «تحفة الأطفال» or «المقدمة الجزرية» on it (50 lines, checked against Wikisource), and an ayah or hadith where one applies.
  - Each lesson has examples from the mushaf, 97 in all. The word is marked inside its ayah, and «في المصحف · ص N» opens the mushaf at that page.
  - Every example's word is an exact substring of its ayah in `quran.json`. The combining-mark order was fixed per word.
  - **«اختبر نفسك»** (`TajweedQuizScreen`, `tajweedQuestions`): 10 «ما الحكم؟» questions from different examples. The three wrong choices come first from the same chapter. The best score is kept in Store `tajweedBest`, and lessons read in `tajweedRead`.
- **«قصص من السنة النبوية»** (/sunnah-stories, `lib/screens/sunnah_stories.dart`, `assets/data/sunnah_stories.json`). It is in «المزيد» and the search.
  - 26 stories the Prophet ﷺ told, among them أصحاب الغار، قاتل المائة، الأبرص والأقرع والأعمى، جريج، and صاحب البطاقة.
  - Each story has its parts, the hadith with its book and number, and its lessons. It uses the shared story page (`ProphetScreen`, read ticks in `sunnahStoriesRead`).
  - Every quoted phrase was checked against the app's hadith server. A hadith from al-Bukhari has a «الحديث كاملًا في صحيح البخاري (N)» button that opens it in the hadith reader. (The page shows it for any hadith with a `ref.b` number.)
- **Reciters** (`assets/data/extra_reciters.json`): 40 → 62, with 22 more TvQuran sets.
  - Riwayat: Warsh (Benmoussa, Kraini, Didi, Chahboun, Nouri) and Rawh 'an Ya'qub (Qarjawi), besides Hafs.
  - Every file was range-checked. Excerpts were found by their duration and left out of the surah lists.
- **Muezzins** (`assets/data/muezzins.json`): 56 → 81. All 206 recording URLs were re-checked.
- **YouTube channels** (`assets/data/channels.json`): 148 → 184.
  - Scholars and preachers 68 → 92, reciters 48 → 53, kids 2 → 9.
  - The kids nasheed channels are ones whose videos say «بدون موسيقى»; the rest of the kids list is Quran-teaching channels.
  - Every new channel's RSS feed answers with videos.
- **More content.**
  - «أذكار الاستيقاظ»: 1 → 4. Added: Bukhari 1154 (من تعارّ من الليل), Tirmidhi 3401, and the last ten ayat of Al Imran from the mushaf text (Bukhari 183).
  - «هل تعلم؟»: 136 → 211, all sourced.
    - Hadith quotes were checked on the hadith server, and ayat against `quran.json`.
    - Quran counts were computed from `quran.json`: 6236 ayat, 604 pages, the surahs that open with «الحمد لله», «قل», «إذا» or the تسبيح, the two sajdas of al-Hajj, and the two ayat that hold every letter (3:154, 48:29).
    - A year of `factsOfDay` still shows every fact.
  - Ayah of the day: 267 → 366, so no day of the year repeats.
- **Quran tab**: three more doors: «أحكام التجويد», «التسميع بالكتابة» and «ورد البقرة».
- **«جديد في غَرْس»** card: `whatsNewVersion` is 1.37.0.
- **Credits** («عن التطبيق»): the TvQuran line names the new reciters and riwayat, and Wikisource is credited for the poem lines.
- **Tests**: `test/content_v137_test.dart`.
  - Tajweed: every example is in its ayah, and the quiz always gives 10 distinct questions with 4 distinct choices.
  - Stories are sourced, and Bukhari numbers go with al-Bukhari.
  - Routes exist.
  - Reciters ≥ 62, with Warsh and Rawh among them.
  - Muezzins have https URLs and credits.
  - Channel ids are valid and listed once.
  - The wake adhkar are sourced.
  - There are 211 facts and 366 daily ayat.

## New in v1.36.1 (Flutter only, Android): no burst of late salawat and adhkar

- **The problem.** flutter_local_notifications' `ScheduledNotificationReceiver` shows a planned notification whenever its alarm arrives, however late. When a phone holds the app's alarms back (battery saving on some phones) or the clock moves forward, every passed salawat, dhikr and reminder posted at once, up to Android's cap of 50 notifications per app. With salawat every 2 min (the default), a 7-hour jump passed about 200 of them. v1.35.0 fixed this only for a reboot (`NotifRestore.kt`).
- **The fix: a gate in front of the plugin's receiver** (`LateNotificationGate.kt`, `NotifGateFactory.kt`). A notification that arrives more than 5 min (`AdhanAlarm.STALE_MS`) after its moment is not shown and makes no sound. A repeating one is still set for its next time (the plugin's own `scheduleNextNotification`), and a one-off leaves the plugin's list, as if it had been shown. Anything else goes to the plugin unchanged.
  - The plugin's alarms name its class (`new Intent(context, ScheduledNotificationReceiver.class)`), so a manifest entry can't redirect them, and a subclass alone is never called. Android 9+ builds every component through the app's `android:appComponentFactory`. `NotifGateFactory` extends androidx's `CoreComponentFactory` (which the manifest replaces with `tools:replace`) and returns the gate for that one class name.
  - The gate sits in the plugin's package (`android/app/src/main/kotlin/com/dexterous/flutterlocalnotifications/`) so it can call the plugin's package-private `buildGson`, `scheduleNextNotification` and `NOTIFICATION_DETAILS` instead of copies of them. If a plugin update renames them, the build fails rather than the gate going quiet. Gson is the plugin's `implementation` dependency, so the app declares it `compileOnly` (2.12.0, the plugin's version); the plugin ships it.
  - The moment of a notification comes from the plugin's own JSON on the alarm: `scheduledDateTime` in `timeZoneName` (every `zonedSchedule`, all of the app's), `millisecondsSinceEpoch` (the old `schedule`), or the last tick from `calledAt` (`periodicallyShow`). Where it can't be told, the plugin shows it as before.
  - Weighed and not chosen: moving the fillers to `AdhanAlarm`'s plan (a native port of every notification's look, channel, payload and tap, and the dated reminders would still burst) and vendoring the plugin (a copy of the whole package to keep in step for one check).
  - Android 7–8.1 (API 24–27) has no component factory, so there the plugin shows late notifications as before.
- **«سجل التنبيهات».** The notifications kept back together (within 2 min of each other) share one entry: kind `notes`, how `held`, `n`, planned from `at` to `to` (`AlertLog.held`). The search for that entry looks past the adhan's own `late` entries logged in between. The screen shows «N إشعارًا فات موعدها», their planned span and when they arrived.
- **Emulator (Android 14, salawat every 2 min, dhikr every 15).**
  - On time with the gate in place: salawat at 22:43, 22:45, 22:47 and 22:54, and a dhikr at 22:48, each posted within 0.12 s of its minute (`notification_enqueue`).
  - The clock moved from 05:49:59 to 12:49:30: 212 notifications held (205 salawat and adhkar, morning adhkar, the Dhuhr alerts), and none posted from before 12:44:30. The three less than 5 min late (12:46, 12:48 and 12:49) posted, and 12:51 posted on its minute. Handling the 215 took 36 s, with no crash and no ANR. Before the gate, all 215 would have posted, up to the cap of 50.
  - The clock moved from 22:48 to 05:48 (quiet hours, so few fillers): 9 held, 0 posted.
  - The clock moved from 22:54 to 05:30, across Fajr: 4 held (salawat, the Fajr alert, «هل صلّيت الفجر؟») in one log entry, between the adhan's own `late` entries; the only post was the native iqama, 1 min late.
  - The clock was put back, `auto_time` was set to 1, and the app was restarted so its plan is fresh (22:56).
- **Tests.** `flutter analyze`: no issues. `flutter test`: 49 pass. The gate is native, so it is tested on the emulator only.

## New in v1.36.0 (Flutter only): home sections that change every day, «هل تعلم؟», «أوقات الفضل اليوم», 65 more advice

- **Home: new sections** (`lib/widgets/daily_cards.dart`; each card loads its own data).
  - **«جديد في غَرْس»** (`WhatsNewCard`): shown under the quick doors until closed. The closed version is saved in Store `whatsNewSeen` (`whatsNewVersion`).
  - **«وقت مبارك الآن»** (`BlessedNowCard`), under the azkar and family cards. It shows what this part of the day is for, its evidence and a countdown with a progress bar. It has a button to the matching screen and one to «أوقات الفضل اليوم».
  - **«اكتشف اليوم»** (`NameOfDayCard`, `DidYouKnowCard`).
    - A name of Allah each day with its meaning; it opens the name's sheet.
    - Three «هل تعلم؟» facts each day, swiped through or tapped by their dots, and shared as an image.
  - **«دعاء اليوم»** (`DuaOfDayCard`): the same du'a as «موسوعة الأدعية» (`DuaLibrary.ofTheDay`), with copy and share. It opens «جوامع الدعاء».
  - **«عمل اليوم بأجر عظيم»** (`DeedOfDayCard`): the deed «أعمال بأجور عظيمة» shows on top, with a «عملتُه اليوم» check in the same store (`deedsDone`). Done days count in `deedOfDayDays` (🔥), and a celebration plays on the check.
- **«أوقات الفضل اليوم»** (/blessed-times, `lib/screens/blessed_times.dart`; in «المزيد» and the search). A timeline of the day from Fajr to Fajr: the part we are in is open and marked «الآن», past parts are dimmed, and the others open on tap with their evidence, share and a button.
  - `lib/services/blessed.dart` works out the parts from the prayer times and the user's iqama per prayer:
    - between adhan and iqama;
    - Fajr to sunrise;
    - sunrise, the 15 minutes without nafl;
    - Duha;
    - the 10 minutes before each prayer;
    - after Dhuhr;
    - Asr to sunset;
    - the first hour of the night;
    - Maghrib to Isha;
    - before sleep;
    - the last third of the night (Maghrib → Fajr ÷ 3).
  - On Friday: the morning of Jumu'ah, the khutbah (45 min), after Jumu'ah, and the last hour from Asr to sunset.
  - Parts never overlap: each starts where the one before ends, which matters for short northern nights.
  - The texts are in `assets/data/blessed_times.json`: an authentic hadith with its reference, or an ayah copied from `quran.json`.
- **«هل تعلم؟»** (/did-you-know, `lib/screens/did_you_know.dart`; in «المزيد» and the search, with its own search group). It has 136 facts in 7 sections, each with its source, in `assets/data/did_you_know.json`. The sections: the Quran, the Seerah, the prophets, the Companions, worship, the holy places, and manners.
  - The Quran counts were checked against the mushaf data: 31 in Ar-Rahman, 10 in Al-Mursalat, a name of Allah in every ayah of Al-Mujadila, Musa 136 times, 15 sajdas, and 86/28.
  - The screen has search, section chips, «فائدة عشوائية», copy and share as an image.
- **65 more advice** in `nasiha.json` (199 in all), in 8 new topics:
  - اغتنام الوقت
  - حفظ اللسان
  - الهاتف والتواصل
  - الهم والقلق
  - الصحبة والأخوة
  - العمل والكسب
  - طلب العلم
  - الصدقة والإحسان
  
  Each has a hadith with its grading, or an ayah copied from `quran.json`, plus a step for the day. A quote that already appears in another advice was replaced. Ayat in an advice now use the Quran font. `nasihaTopics` is public, for the test.
- **Tests.** `test/content_v136_test.dart` checks:
  - every advice is complete, sourced and in a named topic;
  - every fact is sourced, and a year of «facts of the day» shows each one;
  - every blessed time has its text and an existing screen;
  - the parts cover Fajr → Fajr without gaps for a week in Cairo (Friday has its own parts);
  - no overlaps in Oslo in June and December;
  - the cycle before Fajr, and the countdown wording.

## New in v1.35.0 (Flutter only, Android): alerts at the right time, wake-up task, recitations as alarms, 40 more reciters

- **Why alerts rang at the wrong time, and the fixes.**
  - `Notify.sync` re-plans coalesce (`_running`/`_again`): a re-plan asked for while one runs now runs once after it; before, it was dropped (`_syncing` returned 0), so a settings change could leave the old plan in place. A failure inside no longer leaves it half done: the native plan (`Adhan.plan`) is handed over first, then the FLN notifications, each via `_put`, which skips a past time instead of throwing and aborting the rest.
  - After a reboot or an app update, flutter_local_notifications set every cached notification again, including those whose time passed while the phone was off, and Android showed them all at once. `NotifRestore.kt` now replaces the plugin's `ScheduledNotificationBootReceiver` in the manifest. It drops the one-off entries more than a minute old from the plugin's cache (`scheduled_notifications`), then calls the plugin's receiver.
  - `AdhanAlarm.kt` has two chains. Loud events (adhan, alarm, custom with loop) use `setAlarmClock` (REQ 7100). Quiet ones (pre, iqama, short custom) use `setExactAndAllowWhileIdle` (REQ 7102). Before, the iqama and pre-adhan alerts showed in the status bar as «the next alarm» at times that looked wrong.
  - A fire now plays every event not handled yet: `due()` with a `last` mark in the prefs, louder first. Before, it played only the event at the alarm's own moment, so a held-back alarm could play the alarm after the adhan and lose the adhan. Events more than 5 min late are logged `late` and skipped. An alarm past its `until` is logged `expired`. `TIME_SET`/`TIMEZONE_CHANGED` lower `last` when the clock goes back.
  - `setPlan` arms from `max(last, now − 10 s)`, and `buildSchedule` keeps an alert the app sounds itself (`kind`) until its very second (notifications keep the 30 s margin). Before, a re-plan in the half minute before the adhan dropped it and it never rang.
  - `spaceOut(keepKinds:)` keeps every native kind (pre, iqama, custom) on its exact minute; before, only the adhan and alarms did.
  - In Ramadan the Maghrib adhan *is* the iftar alert, on the minute, and the separate iftar alert is only used without prayer alerts. Before, it was moved 5 min out of the adhan window.
- **«سجل التنبيهات»** (/alert-log, linked from alert sounds, alert check and settings). `AlertLog.kt` (prefs `alert_log`, last 150) stores the planned time, the actual time, when it ended and how: stop, mission, snooze, flip, call, done, limit, replaced, busy, late, expired, silent, refused, error. The screen shows on time / late by N / before, Arabic labels, tests marked, and a clear button. MethodChannel `log`, `clearLog`; `stop` takes `how`.
- **«مهمة الاستيقاظ» for the Fajr alarm.** `AlertSounds.fajrMission` is none, tasbih or dua. The Fajr alarm event gets `mission` and `flip: false`. Its notification shows «🔓 افتحه وأتمّ المهمة لإيقافه» instead of «إيقاف», and the alarm screen (via `Adhan.current()`) stops it only after 33 taps of «سبحان الله» or reading the waking dua (Bukhari 6312, button after 6 s). Snooze stays, and is hidden when snooze is 0, since that would stop it.
- **Iqama per prayer.** `NotifySettings.iqamaBy` (`iqamaMinutes(prayer)`, falls back to `iqama`) sets the alert, the home countdown (tap the card to change it for that prayer) and the prayer-times row; rows are in «أصوات التنبيهات».
- **«ساعات الهدوء».** `quietHours`, `quietFrom` and `quietTo`, with overnight wrap. Salawat and adhkar fillers skip them. A reminder inside them waits for their end if that is ≤ `quietDelayMax` (120 min), so morning adhkar before 6:00 move to 6:00; otherwise it is skipped, such as sleep adhkar or the last-third reminder. Prayer alerts (adhan, alarm, pre, iqama, «هل صلّيت؟») are never held back.
- **«تلاوة من القرآن…» as any alert's sound** (`lib/screens/recitation_sound.dart`). Pick a reciter (search; Hafs murattal first) and a surah (short ones suggested first). It is downloaded once to `files/sounds/quran_<reciter>_<moshaf>_<n>.mp3` with progress, and referenced as `file:`, named in `AlertSounds.names`.
- **40 more reciters** in `assets/data/extra_reciters.json`, merged into `Reciters.all()` by `extraReciters()`; names already known are skipped.
  - محمد أحمد حسن has 14 Hafs surahs plus 5 radio recordings and Warsh, Soussi and Ibn Wardan samples.
  - 20 whole or nearly whole murattal sets: الشحات أنور, الهنداوي, الرزيقي, الطنطاوي, محمود حسين منصور, حصان, معاطي, صلاح الجمل, الطوخي, علاء عقل, الحسيني, عبادة, الفار, السبيل, الشوربجي, العقل, الكنتاوي, جلهوم, الخليفي, and الختمة المشتركة.
  - 7 partial sets.
  - 12 classic mujawwad selections, marked `partial`: shown «مختارات» with «(مختارات)» after each surah, and never allowed as the mushaf's default reciter.
  - `Moshaf.files` (a per-surah URL map), `Moshaf.url(n)`, `Moshaf.complete` and `sourceName()`.
  - Sources are credited in «عن التطبيق» and on the reciter screen: Internet Archive, TvQuran (non-commercial use) and the reciter's own site. The bundled list also shows offline when mp3quran was never loaded.
- **Tests.** `test/alerts_v135_test.dart` covers iqama per prayer, the iftar on the minute, native kinds keeping their minute, quiet hours overnight and same-day, the Fajr mission, a re-plan 20 s before the adhan, and settings JSON. `test/extra_reciters_test.dart` and `test/tz_egypt_test.dart` (the bundled tz data knows Egypt's summer time, +3 in July) are new too. 42 tests pass.
- **Emulator (Android 14).**
  - The mission rang on «جرّب»; the notification had no stop button; it was still ringing after 32 taps and stopped on the 33rd, logged `mission`.
  - A quiet custom alert started the service in the background (`ALARM_MANAGER_WHILE_IDLE` allowed).
  - A simulated restart two hours later dropped 70 past notifications, posted none, and re-armed 316 plus both chains.
  - A 6-min-late Fajr alarm was logged `late` and stayed silent; the Fajr adhan rang at 05:06:02 with the app closed and was logged `stop`.
  - The Fatiha by محمد أحمد حسن downloaded (925 KB) and rang as the alarm on the alarm stream.
  - An archive.org selection streamed in «الاستماع», and the default-reciter guard showed.
  - Iqama Fajr 25 moved the alert to 05:29; with quiet hours on, only prayer alerts stay between 23:00 and 06:00.

## New in v1.34.0 (Flutter only, Android): full control of the adhan and every alert's sound

- One player for every alert with a sound. `AdhanService.kt` now plays an *event*, not only the adhan: `kind` adhan | alarm | pre | iqama | custom, `sound` (`raw:` in the app, `file:` a downloaded muezzin or a picked audio file, `uri:` a picked phone tone, `tone:alarm|ringtone|notification`, `url:` for previews, `none` = vibration only), `volume` (−1 = the phone's alarm volume, else 1–100 %: the alarm stream is set while it rings and put back after, unless the person moved it meanwhile), `fade` (seconds to rise), `loop` (repeat after a 1.5 s gap until stopped), `maxMs`, `vibrate`, `flip` (face down for ~0.7 s after being face up stops it), `snooze`/`until`, `fullScreen`, `route`, `keep` (a quiet notification is left behind on channel `alert_done`). Overlaps: the adhan and alarms outrank custom alerts, which outrank pre/iqama; a lower one arriving while a higher one rings only leaves its notification. Channel `alert_sound` replaces `adhan_playing`. A missing file falls back to the built-in adhan (adhan) or the phone's alarm tone.
- «لا يقف إلا بأمرك»: `AlertSounds.adhanRepeat` (default on) loops the adhan until «⏹ إيقاف الأذان», turning the phone over (`flipToStop`, default on) or a phone call. Per prayer: full, «أوله فقط» (30 s, 1.5 s fade at the end) or silent. Optional vibration and the dua after the adhan (Bukhari 614) in the notification.
- `AdhanAlarm.kt`: the plan (prefs `adhan_plan`/`items`) holds whole events; several due in the same second all start, louder kinds first. Snoozes live apart (`snoozed`) so re-planning keeps them; a snooze never rings past `until` (a minute before the adhan). v1.33.3 alarms (title/body extras) still play.
- `Notify.sync`: with exact alarms and the native side present, the adhan, the alarms (before each prayer and Qiyam), «اقترب موعد الصلاة», the iqama alert and custom alerts all become events (`Planned.kind`; `spaceOut` keeps `until`/`kind` when it moves an alert); the prayer alert with «صلّيت» stays an FLN notification on the silent `prayer2_byapp`. Otherwise everything is as before. `cancelAll` → `cancelAllPendingNotifications`, so re-planning no longer removes a ringing alarm or a waiting prayer alert from the tray.
- Muezzins (`lib/services/muezzins.dart`, `assets/data/muezzins.json`): 56 recordings found by a web search (Haramain 18, Egypt 10, Gulf 8, al-Aqsa/Levant 3, Turkey 8, Maghreb 5, others 4), 28 with a Fajr version (played for Fajr). Listen online first, download once into app documents `muezzins/` (http follows archive.org's redirects), then offline; choose one for all prayers, one for Fajr and one for any prayer. Sources and licences are shown per recording and in «عن التطبيق»: Internet Archive, Assabile (13 are 16–32 kbps, marked «جودة منخفضة»), AlAdhan, metinkale38/prayer-times-android, Wikimedia Commons (two CC BY-SA 4.0). Left out: Sabah Fakhri (a 1985 recording tagged public domain without grounds), AlAdhan `a3` (from Karl Jenkins' *The Armed Man*), unlicensed GitHub copies.
- Screens: «الأذان والمؤذن» (/adhan), «اختر المؤذن» (/muezzins?for=all|Fajr|Dhuhr…, search, region chips, «معه أذان الفجر»), «أصوات التنبيهات» (/alert-sounds: sound, volume, rise, snooze length, vibration and repeat for the alarm, pre-adhan and iqama alerts; «جرّب» for each), «تنبيهاتي» (/custom-alerts, Store `customAlerts`: a clock time or minutes before/after any prayer, every prayer, mid-night or the last third; daily, weekdays, Hijri days of the month, or once; one Hijri month only, e.g. Ramadan; own sound/volume/«حتى أوقفه»; 10 ready ideas) and «فحص التنبيهات» (/alert-check: notifications, exact alarms, battery optimisation, alarm volume, Do Not Disturb, full screen, the playing channel, the prayer sound, strict-OEM advice, the next armed event). Sound picker: the app's sounds, downloaded muezzins, the phone's tones (`RingtoneManager` picker) or any audio file (copied into `files/sounds`). Linked from Settings «الصلاة» and «منبهات الصلاة». Store key `sounds` (`AlertSounds`); the old `alarmSound` chime carries over.
- `MainActivity` (channel `sadaqa/adhan`): plan, test, stop, snooze, clearSnoozes, playing, current, next, takeRoute (+ `route` pushed on `onNewIntent`: a ringing alert's notification and the alarm's full-screen intent open its screen), preview/stopPreview (alarm stream at the chosen volume; `preview` state events back to Dart), pickTone, pickFile, status, setAlarmVolume, open (battery, exact, fullScreen, notifications, channel, dnd, sound, app). New permission `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS`.
- Tested on the emulator (Android 14): «جرّب» rings in ~5 s (it no longer waits for `Notify.sync`); the adhan loops with a 1.5 s gap; turning the phone over stops it; a 40 % volume sets the alarm stream and puts it back; a downloaded muezzin plays from `muezzins/` (its Fajr file at Fajr); «غفوة ٥ د» from the shade re-arms and rings again five minutes later as «(بعد الغفوة)»; a snooze too close to the adhan is refused with a note instead; custom alerts reach the plan as `kind: custom` and «جرّبه الآن» plays and leaves its notification.

## New in v1.33.3 (Flutter only, Android): the adhan plays to its end

- Bug: the adhan stopped the moment the user touched the phone, pulled down the notification shade or opened another app. Cause: it was the prayer notification's sound (channel `prayer2_adhan`), which Android plays itself (SystemUI's ringtone player) and cuts as soon as the user attends to the notification (shade revealed, the alert tapped or swiped, a volume key, unlocking on many phones). Re-planning the reminders (`cancelAll` when the app opens) also took the ringing alert down, and its sound with it. Seen on the emulator: SystemUI's player `USAGE_ALARM` started at 16:38:24.9 and was stopped and released at 16:38:27.1, as the shade opened.
- Fix: the app plays the adhan itself. `AdhanService.kt` is a foreground service (`mediaPlayback`) with a `MediaPlayer` on the alarm stream (`USAGE_ALARM`, partial wake lock). It takes transient audio focus, so music pauses and comes back after, and ignores losing it to other apps. It stops only when the adhan ends, on «⏹ إيقاف الأذان» in its notification (its own group `sadaqa.adhan`, so Android never folds it into the app's bundle; swiping it away brings it back), or for a phone or VoIP call. Do Not Disturb still mutes it when DND blocks alarms.
- Scheduling: `AdhanAlarm.kt` keeps the coming adhans the app hands over (`lib/services/adhan.dart`, channel `sadaqa/adhan`, sent by `Notify.sync`). Only the next one holds an alarm clock (the reminders already use ~470 of Android's ~500 alarms), and each adhan arms the next. `AdhanReceiver` re-arms after a reboot, an app update or a clock/time-zone change, and skips an adhan more than 5 minutes late. If Android ever refuses the service, the old notification-sound adhan plays (`adhan_fallback`).
- The prayer alert itself (with «صلّيت» / «صلّيت جماعة» / «إغلاق») moves to the silent channel `prayer2_byapp` when «الأذان» is the chosen sound and exact alarms are allowed; otherwise everything is as before. «جرّب تنبيه الصلاة» plays the adhan the same way. «اقترب موعد الصلاة» used the adhan sound before the adhan time; it now uses the chime.
- The web app schedules no notifications (`notificationsSupported` is false on web), so nothing changes there. The React Native Android build (no longer built) still plays the adhan as a notification sound.

## New in v1.33.2 (app and web): readable colours in both looks

- The playing podcast episode (web) sat on a fixed cream fill, so its light dark-look text vanished; it now uses a clay edge on `goldSoft`. The same fixed light fills went from radio/listen rows, the Quran index, hifz ayahs, quiz wrong answers, season rows, lessons, learn quotes and kids stickers.
- Banner gradients (`G` primary/gold/sky/rose, season looks, plan colours in `plans.json`, Hisn/Sunnah duas, the iqama card) start darker so cream and white text keep 4.5:1. Stat chips, pills (garden, sadaqat log, tracker streak, deceased, seerah range, daily hadith grade) and selected-chip count bubbles on them use a dark veil instead of a white one. The banner blob is 5%.
- White buttons on the dark look use the fixed deep fills (`FILL` / `C.*Fill`), not the accents that turn light.
- Kids: tiles, buttons and games deepen their bright colours for white text (`kidFace` / `kidGrad`); kid colours used as text on a card go through `kidInk` (deeper on light, lighter on dark).
- Secondary white text on fills is 90% (`C.onFillSoft` in Flutter) instead of 55–75%; the mushaf night bar is dark; the date converter label uses `goldLight`.

## New in v1.33.1 (app and web): spacing between cards

- Web: a component that returned a fragment of cards inside `Screen` got no gap between them (Screen spaces only its own children). Volunteer fasting (the coming days, «سجلّي», kinds, rulings), «أحبابنا» (both «أحبابي» and «ادعُ للجميع») and the kids' Names of Allah «تعلّم» now return a `View` with `gap: S.md`. The library list leaves room between a century label and the first book under it.
- Flutter: «أحبابنا» spaces its empty-state cards and the error/retry pair; wrapping tag and chip rows (reciters, Laylat al-Qadr nights) have `runSpacing`; «المزيد» → «عرض المزيد».

## New in v1.33.0 (app and web): «غَرْس»

- New name on both platforms: «غَرْس» with the tagline «ازرع اليوم ما تحصده غدًا» (app label, web title, home header, intro, About, share texts and footers, notifications). The name comes from Bukhari 2320 / Muslim 1553 (planting), quoted on About under «لماذا «غَرْس»؟». The deceased tab is now «أحبابنا»; texts that literally say «صدقة جارية» (Muslim 1631, «أفكار لصدقة جارية») stay. Package id, folders and the web address are unchanged. Design: docs/superpowers/specs/2026-12-07-ghars-rebrand-design.md.
- New logo: a two-leaf sprout with a bud inside a mihrab arch over a line of clay soil (web src/components/Logo.tsx `LOGO_PATHS`, `LogoMark`, `Logo`). Every icon on both platforms is rendered from those paths by sadaqa/scripts/make-icons.mjs (web icon, favicon, adaptive icon layers, splash; Flutter mipmaps, splash_logo, ic_stat_sadaqa, assets/images/*, assets/brand/*.png and *.svg, and the cream mark assets/images/mark.png for the home header). Splash and adaptive-icon background #34431A.
- New palette, same token names: olive primary #4A5D23, clay accent (`gold`) #A84B26, sand page #F6F1E7; dark look on a deep olive night (#12140F, primary #A8BF7A, gold #E39A72). Fixed fills primaryFill #4A5D23 / goldFill #A9532F; cream goldLight #F7EBDD and light clay goldOnDark #F0A27E on dark banners; onPrimaryMuted #E6ECD6. Gradients G.primary #5A6F2C→#2F3C17, G.gold #CF7A4E→#9E4826, G.dusk #3F5527→#26331A. Old emerald, teal and mustard hexes in screens, tiles, plans.json and confetti moved to olive and clay.
- Redesign layer: the star pattern behind banners is now a leaf pattern (`StarPattern` keeps its name); the home header shows the logo mark; the prayer-time sky follows the new palette (olive day, clay dusk, olive night, darker horizon so the prayer strip reads) with a deep olive frame (heroFrame / HERO_FRAME) and peach for the next prayer's time; share-card looks «زيتوني / ليلي / طيني / ورقي». Readable on both looks: web contrast pass over home, «المزيد», garden, lasting deeds, About, deceased, azkar, Quran, journey and settings in light and dark.
- «غِراس الجنة» (/garden, screens/garden.dart, services/garden.dart, widgets/garden_card.dart; web app/garden.tsx, src/garden.ts, src/components/GardenCard.tsx): a dhikr counter that plants your garden. «سبحان الله العظيم وبحمده» plants a palm (Tirmidhi 3464, al-Albani: sahih); the four words plant a tree each (Tirmidhi 3462, al-Albani: hasan). Rows of ten, today / last 7 days / all, at most 60 icons then «+N». Store `garden` {date: {palm, four}}, 400 days, device only. A garden card on home; also in «المزيد» («غَرْسك») and the search.
- «أعمالٌ يجري أجرها» (/lasting-deeds, screens/lasting_deeds.dart; web app/lasting-deeds.tsx, src/lastingDeeds.ts): the deeds whose reward continues after death from Muslim 1631, Ibn Majah 242 (al-Albani: hasan) and Bukhari 2320, nine deed cards with their evidence, ideas in the app's own words, a link where the app can help (سجلّ صدقاتي، الموسوعة، أحبابنا، المصحف، المساجد، غِراس الجنة) and a private «فعلتُه» checklist (Store `lastingDeeds` {id: date}). In «المزيد» («غَرْسك») and the search.

## New in v1.32.0 (app and web)

- Redesign across the app and the web: a brighter page (C.bg) with a hairline edge on every card (C.hairline, R.card 22) and a softer lift; section titles with a short gold bar and an action pill; tile grids on one shared panel where each tile is a bright gradient squircle and a one-line label (TileGrid `panel`, on by default when every child is a Tile; grids of custom cards keep their cards); taller, rounder buttons (R.button 16); start-aligned, bolder app-bar titles; a deep-emerald floating dock with the picked tab in gold (dark theme: a night card).
- «المزيد»: a search pill, a compact «رحلتي» strip, «انتقل إلى» chips that glide to a section, and settings/about as one grouped card.
- The «ما الجديد» sheet after an update is gone (app and web).
- Readable on both looks: light gold and muted text are deeper (C.gold, C.muted); white text never sits on the lighter dark-theme accents any more: filled buttons, chips, pills and banners use fixed deep fills (C.primaryFill / goldFill / skyFill / roseFill, C.fill(); web FILL). Fixed text that vanished on the dark look: About's «مجاني بالكامل» box and licence chips; on the web also the Quran text in tafsir, the ayah sheet, Quran search, hifz and topics (C.quranInk), deep-green labels (C.primaryInk), the mushaf header line, search pills and tasbih chips with a fixed white background. Checked on the web with a contrast pass over every screen in both looks. Second pass: light gold is deeper again (#9C6C22) so gold text reads on white and on pale-gold pills; gold on green or dark banners uses fixed light tokens (hero kicker and «ذكر اليوم» C.goldLight; streak flames, the qibla mark, the mushaf bookmark and tracker marks C.goldOnDark); kids buttons and counters deepen a too-light face for white text (kidFace(), both platforms).
- «تقريري الأسبوعي» (/weekly-report, screens/weekly_report.dart, services/weekly.dart; web app/weekly-report.tsx, src/weekly.ts): this week (the last 7 days) against the week before from tracker, pagesRead and readGoal (read only): a score out of 100 (prayers ½, morning/evening azkar ⅕, Quran pages against the goal ⅕, other habits 1/10), five-prayer streak, best day, a 7×5 prayer chart (prayed / congregation / not logged by icon), six comparison tiles with «زاد / نقص / كما هو», share as a short summary.
- «سنن النوم» (/sleep-sunnah, screens/sleep_sunnah.dart; web app/sleep-sunnah.tsx): ten sunan before sleep with their sources, ticked per night (Store sleepSunnah {date: [ids]}, 60 nights; a night runs to 5 a.m.), a ring, the last seven nights, links to أذكار النوم and the mushaf pages.
- «سجلّ صدقاتي» (/sadaqat-log, screens/sadaqat_log.dart, services/sadaqat.dart; web app/sadaqat-log.tsx, src/sadaqat.ts): a private log of one's own charity kept only on the device (Store sadaqatLog, 400 days; kinds مال/طعام/كسوة/كلمة طيبة/ابتسامة/مساعدة/إماطة أذى/أخرى), today/this month/streak, with a note that hidden charity is better. The app collects and sends no money.
- «احفظ الأربعين» (/nawawi-hifz, screens/nawawi_hifz.dart; web app/nawawi-hifz.tsx): memorise the Nawawi forty by hiding words (four levels, tap to reveal) and review on a schedule of 1, 3, 7, 14 then 30 days (Store nawawiHifzReview); «حفظته» shares Store nawawiHifz with «الأربعون النووية».

## New in v1.31.0 (Flutter only)

- Home header redesigned (lib/widgets/prayer_hero.dart): a sky gradient that follows the time of day with stars at night, the brand with search and bell buttons, the Hijri date and city as glass chips, the next prayer (icon, name, adhan time, «مواقيت اليوم والشهر») beside a ring that fills from the last prayer to the next with clock ticks, the countdown and «٪ من الوقت» inside and the sun or moon riding its edge (pulses in the last 15 minutes). The prayer strip is now a glass timeline inside the header: a line through the day gold up to now, ticked prayers as gold checks, the next one lit, a missed one outlined; under it «حان وقت الظهر، اضغط هنا إذا صلّيت» for the prayer whose time has come and isn't ticked (else the hint). No more overlapping offsets below the header.

## New in v1.30.0 (Flutter only)

- «إحصائيات القراءة» (/reading-stats, lib/screens/reading_stats.dart): mushaf pages read per day (a page counts after ten seconds on screen; Store pagesRead {date: [pages]}, 120 days, QuranTools.notePage / pagesReadByDay), a daily goal of 2–40 pages (Store readGoal, default 5), the days-in-a-row streak, the last seven days as bars, this month's pages and juz' read. Reaching the goal while reading shows «أتممت وردك اليوم». Linked from «المزيد», the search, and the ring on home's «أكمل القراءة» card (today's pages / goal).
- Prayer times: the iqama time under each prayer (NotifySettings.iqama).
- Tiles keep a one-line label everywhere (a long one shrinks to fit instead of wrapping).
- Home: the morning/evening azkar tile follows the same Asr/Fajr switch as the azkar card; compact iqama chips on one row; the what's-new title keeps the version in order.
- Fixes: «أكمل القراءة» repeated «سورة» (names in quran.json already carry it); tracker stat labels and the family leader banner on one line, with «صلاة واحدة/صلاتان/صلوات» (prayersN).

## New in v1.29.0 (Flutter and web)

The web app (`../sadaqa`, sadaqa-zeta.vercel.app) caught up with every Flutter-only feature of v1.20.0–v1.27.0 on 2026-12-07 (not yet the v1.28.0 items above). Its big content files now live in `public/data/*.json` and load on demand. This batch was built on both platforms.

| Area | Flutter | Web | Notes |
|---|---|---|---|
| «احفظ مع المعلّم» (kids) | `screens/kids_teacher.dart`, `/kids-teacher` | `app/kids/teacher.tsx`, `src/kids/extra/teacher.ts` | Per-ayah teaching recitations from everyayah.com: Minshawi with children (`Minshawy_Teacher_128kbps`) or Husary al-Mu'allim (`Husary_Muallim_128kbps`). Basmala before every surah but 1 and 9. Each ayah 1/3/5 times. The ayah being heard is highlighted and kept in view; tap an ayah to start there. A cheer at the end. The surah's star (`kidsStars` "surah:S"); prefs in `kidsTeacher`. Also a hub tile and a headphones button on every surah in «سور أحفظها». |
| «أسماء الله الحسنى» for kids | `screens/kids_asma.dart`, `/kids-asma` | `app/kids/asma.tsx` | One name at a time with its meaning and the ayah that names it. «أعرفه» earns a star (`kidsStars` "asma:i"); place kept in `kidsAsmaAt`. «اختبرني»: up to 5 meaning→name questions from the names the child knows. |
| «ظلّ الرسمة» game | `screens/kids_shadow.dart` | `src/kids/extra/ShadowGame.tsx` | 8 rounds; pick the drawing that owns the shadow (3 choices, then 4); game id `shadow`. |
| «رتّب خطوات العمرة» / «رحلة الحج بالترتيب» | `kids_games.dart` `_orderSets` | `src/kids/extra/hajjSets.ts` | Two more order games (`order_umrah`, `order_hajj`), following «دليل المناسك» and Jabir's hadith (Muslim 1218), with «افعل ولا حرج» noted. Games are now 15. |
| «مفكرة الفوائد» | `screens/fawaid.dart`, `/fawaid` | `app/fawaid.tsx` | Write down benefits with an optional source and one of 7 tags. Search ignores diacritics; tag chips; pin; copy; share as image; two-tap delete; «راجع فائدة» shows one at random. Store `fawaid`. |

## New in v1.28.0 (Flutter only)

Ideas taken from a review of the «بيت المسلم» App Store listing and preview video, built in our own design.

- «متابعة الصلاة» rebuilt (lib/screens/tracker.dart): today's five prayers as a tappable timeline (not prayed / prayed / in congregation), the current streak, this week's chips «n/٥», a month calendar (Saturday first, days tinted by prayers prayed, arrows to past months), the longest streak, and 12 badges (first prayer, a full day, 3/7/30/40-day streaks, 10/100 in congregation, 30 Fajr, 100/500/1000 prayers); a newly earned badge opens a sheet.
- «صلاة الأسرة» (/family-prayers, lib/screens/family_prayers.dart; Store familyMembers, familyLog, familyAzkar, 60 days): up to 12 people with a colour, each with five prayer pills; today's «أتمّ صلوات اليوم x من n», the week's leader, a shared weekly summary (Taha 132), and «ذكر أسرتك» — morning, evening and salawat with who joined.
- «ورد البقرة اليومي» (/baqara, lib/screens/baqara_wird.dart; Store baqaraWird, baqaraDays): Surat al-Baqarah every day in five portions of the Madinah mushaf (pages 2–11, 12–21, 22–31, 32–40, 41–49), one after each prayer, with a ring, streak and «اقرأ» into the mushaf; optional reminder 30 minutes after each adhan (NotifySettings.baqara). Hadiths Muslim 804 and 780.
- «التسميع بالكتابة» (/recite-write, lib/screens/recite_write.dart, lib/util/recite_match.dart + test): pick a surah and ayah, type from memory, and the hidden words appear one by one as they match (tashkeel, hamza seats, ة/ه and pause marks ignored); «كلمة» hint, «أظهر الآية», resume where you stopped (Store reciteWrite). Linked from «الحفظ والمراجعة».
- Home: an iqama countdown between each adhan and its iqama (minutes set per mosque, 5–30; tap to change), half-width cards for this time's azkar («حان وقتها» / «قرأتها ✓») and «صلاة الأسرة», and «ابدأ يومك» ordered by what you open most (Store tileUses; the order is fixed while the screen is open).
- Alerts (NotifySettings iqama, iqamaAlert, duha, baqara): two minutes before the iqama, Duha 20 minutes after sunrise (Muslim: «ركعتان يركعهما من الضحى»), and the Baqarah portions.
- «فضل الذكر» on 11 morning and 11 evening adhkar (azkar.json `fadl`, shown in a sheet): Ayat al-Kursi (an-Nasa'i al-Kubra, al-Hakim), the three Quls (Abu Dawud 5082, at-Tirmidhi 3575), Sayyid al-Istighfar (Bukhari 6306), «بسم الله الذي لا يضر» (at-Tirmidhi 3388, Abu Dawud 5088), «سبحان الله وبحمده عدد خلقه» and «أعوذ بكلمات الله التامات» (Muslim), Subhan Allah wa bihamdihi ×100 (Muslim), the tahlil ×10 (Bukhari 6404), salawat and istighfar (Muslim) — wording checked against the hadith API.
- Azkar reader: today's progress is kept if you leave (Store azkarLeft), each dhikr has a ring counter, the list moves on to the next dhikr by itself, A−/A+ font size (Store azkarFont), «من البداية», and a completion dialog. Fix: finishing the morning/evening azkar a second time in a day used to untick it (Tracker.setHabit).
- «مؤقت النوم» on the player bar: 5–90 minutes, the last 20 seconds fade out, the bar shows the minutes left (Player.sleep / sleepAt).
- Home: «أكمل القراءة» (last mushaf page, its surah and a ring of the 604 pages), and after ticking a prayer a «أذكار بعد الصلاة» shortcut.
- «ما الجديد» sheet once after an update (Store whatsNewSeen; skipped on a fresh install).

Not taken: voice-counted tasbih, a video maker, a home-widget designer, Warsh/Shamarly mushafs, coloured tajweed, asbab al-nuzul, iOS Live Activities, and a downloads manager — they need new licensed content, native platform work, or don't fit an offline free app.

## New in v1.27.0 (Flutter only)

- «صح ولا غلط؟» (kids game `truefalse`, lib/screens/kids_play.dart TrueFalseGame): 10 cards from 35 clear facts (prayers, pillars, surahs, manners, prophets' stories); drag a card right for «صح» or left for «غلط» (it leans, tilts and shows a stamp) or tap the buttons; then the answer with a short reason (ayat 2:185, 97:3, 21:87, 2:127, 4:86 quoted exactly). 9+ right = 3 stars.
- «عدّ معي» (kids game `count`, same file CountGame): 8 rounds of 1–5 then up to 10 pictures (stars, crescents, fish, flowers…); tap each to number it, then pick the number (digit + word: واحد … عشرة) from three; a wrong pick shakes. Kids games: 10 → 12.
- «قبل النوم مع نور» (/kids-bedtime, lib/screens/kids_bedtime.dart, Store kidsBedtime {night: [ids]} 14 nights, kidsBedtimeDays): a night-sky header with twinkling stars, the moon and Noor (sleepy once done), six sleep sunnahs to tick — teeth (السواك مطهرة للفم، النسائي), wudu (متفق عليه), al-Mu'awwidhat ×3 (Bukhari), Ayat al-Kursi (Bukhari), 33/33/34 tasbih (متفق عليه), sleeping on the right side with «بِاسْمِكَ اللَّهُمَّ أَمُوتُ وَأَحْيَا» (Bukhari) — this week's lit moons, «حكاية قبل النوم»; a full night earns a star (in kidsHabitStars). A night runs until 5 a.m. From 7 p.m. the kids hub shows «حان وقت النوم؟» until tonight's routine is done.
- Noor has a fourth mood, `NoorMood.sleepy`: closed eyes, a small «o» mouth and floating «z».
- The kids hub has 15 sections (bedtime added); a lone last tile spans the row.
- «سور أحفظها» 15 → 25 (العاديات، الزلزلة، القدر، العلق، التين، الشرح، الضحى، الليل، الشمس، الأعلى), each with why it's worth learning.
- «ملصقاتي» 24 → 36 stickers (up to 250 stars; ayat 21:87, 21:69, 55:5, 13:13 quoted exactly); «كأس البطل» stays at 120 stars.
- Fix: prayer/adhkar logs kept only 60 days, and habit stars are counted from them, so old stars (and levels, stickers) slowly disappeared; they now keep ten years.

## New in v1.26.0 (Flutter only)

- «حروفي» (/kids-letters, lib/screens/kids_letters.dart, Store kidsLettersSeen): the 28 Arabic letters as big colourful tiles; each opens a swipeable page with the letter (tap it: it bounces and bursts into stars), its name, a picture-word that starts with it, and its shapes alone / at the start / middle / end of a word (zero-width joiners; ا د ذ ر ز و have no start/middle shapes). Game «أين الحرف؟» (kids game `letters`): 8 rounds, pick the picture-word that starts with the letter.
- «سبّح مع نور» (/kids-tasbih, lib/screens/kids_tasbih.dart, Store kidsTasbih dates): the after-prayer dhikr for children — سبحان الله ٣٣، الحمد لله ٣٣، الله أكبر ٣٣ and «لا إله إلا الله وحده لا شريك له…» to make a hundred (Muslim 597); a ring of 33 beads lights up per tap with a pop, a burst at each set, one star per day when finished (counted in kidsTotalStars).
- «ارسم ولوّن» (/kids-draw, lib/screens/kids_draw.dart): finger painting with 10 crayons, three brush sizes, eraser, stamps (star, crescent, mosque, heart, flower, sun, cloud, tree), faint pictures to trace (mosque, lantern, crescent, house, flower), undo, new page, save to the gallery or share.
- «ملصقاتي» (lib/screens/kids_stickers.dart): a 24-sticker album unlocked by stars (1 → 120); locked stickers show how many stars they need, the next one pulses; an open sticker flips in with confetti and one short true thing to learn (ayat 21:30 and 78:7 quoted exactly, otherwise well-known authentic meanings). The hub announces each new sticker once (Store kidsStickersSeen).
- «كوّن الكلمة» (kids game `words`, kids_letters.dart WordGame): a picture, empty boxes and its word's letters shuffled; tap them in order (6 words of 2–4 letters), the joined word pops in at the end.
- «صلواتي الخمس» (/kids-prayers, lib/screens/kids_prayers.dart, Store kidsPrayers {date: [ids]}): five big prayer cards with today's times, tick each prayed one (burst + star), this week as dots; a day with all five earns a star. Parents' note: «مروا أولادكم بالصلاة وهم أبناء سبع سنين» (Abu Dawud).
- «أذكاري الصغيرة» (/kids-azkar, same file, Store kidsAzkar {date: ['m','e']}): morning/evening switch; al-Ikhlas + al-Mu'awwidhatayn ×3, «بسم الله الذي لا يضر…» ×3, «رضيت بالله ربًا…» ×3, «اللهم بك أصبحنا/أمسينا…», «أعوذ بكلمات الله التامات…» ×3 (evening), «سبحان الله وبحمده» ×100 — each with a simple meaning and a tap counter; a finished session earns a star. Habit stars count in kidsTotalStars (kidsHabitStars).
- «حكايات للأطفال» grows from 20 to 30 stories: آدم، هود، صالح، شعيب، أيوب، زكريا ويحيى، أصحاب البستان (القلم)، the man who gave water to a thirsty dog (Bukhari 2363, Muslim 2244), the three men in the cave (Bukhari 2272, Muslim 2743) and the Ansari host (59:9; Bukhari 3798, Muslim 2054). Every ayah field is the exact quran.json text and every ﴿…﴾ in a page is found in quran_search.json; no physical description of any prophet or Companion.
- The kids hub now has 14 sections (letters, prayers, adhkar, tasbih, drawing and stickers added).
- Motion: every TileGrid tile fades and rises in one after another (FadeIn per tile).
- Simpler screens: `TileGrid(limit:, id:)` shows the first rows and folds the rest behind «عرض المزيد (n)» (animated unfold with staggered tiles, «عرض أقل» folds back and scrolls the grid into view; unfolded grids stay open while the app runs). Used on home («ابدأ يومك» 8 of 16, the learning grid 4 of 10 with ركن الطفل and دليل الصلاة first), «المزيد» (Quran, worship — most-used six first — and knowledge: 6 each), library, reference, adhkar and Hisn al-Muslim sections.
- «آخر ما فتحته» at the top of «المزيد»: the last three sections opened from any tile (Store recentTiles).
- Arrows fixed for Arabic everywhere: Flutter mirrors chevron/arrow icons in RTL, so the «open» chevrons (written as chevron_left) pointed right; they now point left (chevron_right, mirrored). Prev/next pairs in fasting, seasons, hadith reader and letters swapped; back buttons in the mushaf and city search point right; search «go» buttons point left; «‹» in challenges; salam right/left use east/west (never mirrored). AppButton/KidButton `iconEnd` puts «next» arrows after the label («التالي ←»).
- Prayer steps (StepsScreen): «السابق →» / «التالي ←» instead of «السابقة / التالية», «تمّ بحمد الله ✓» on the last step, animated progress, «١ من ٢٣ · title» under it, a «كل الخطوات» sheet (app-bar button or tap the counter) to see the whole prayer and jump to a step; «ابدأ الصلاة معي».
- «كوّن الكلمة»: 14 more picture-words (قلب، باب، ماء، سمك، قطة، شجرة، وردة، نحلة، بحر، مظلة، كرة، ساعة، قلم، نار) and «ساعدني يا نور», which lights up the next right letter (counts as one try). Kids game cards keep their subtitle on one line.

## New in v1.25.0 (Flutter only)

- Children's corner redesigned (lib/screens/kids.dart, lib/widgets/kids_ui.dart): «نور», an animated lantern mascot that blinks, sways and cheers; a sky hero with the child's stars, seven levels (نجم صغير → نجم ساطع, Store kidsLevel) and a progress bar; «دعاء اليوم» with «حفظتُه! أعطني نجمة»; big gradient section tiles (أدعيتي، حكايات، ألعاب، سور أحفظها، آدابي، مسابقة، أركان ديني، قصص الأنبياء), each with its own page. Every star, level-up and game win shows a celebration pop-up with confetti (`celebrate()`), instead of a snackbar.
- «حكايات للأطفال» (/kids-stories, lib/screens/kids_stories.dart + assets/data/kids_stories.json): 20 stories of the prophets, the Qur'an, the seerah and the Companions, retold for 5–10 year olds only from the app's verified data; page-by-page reader with a big illustration, the story's ayah (exact Mushaf text), «ماذا نتعلّم؟» and a question that earns a star.
- «ألعاب الأطفال» (/kids-games, lib/screens/kids_games.dart, best stars in Store kidsGameStars): memory match (three levels, each pair teaches a short fact), «رتّب خطوات الوضوء» (Bukhari 159 / Muslim 226), «رتّب خطوات الصلاة», «أركان الإيمان بالترتيب» (Muslim 8), and «أكمل الآية» from the short surahs (Mushaf text).
- Kids hub extras: the child's name (Store kidName) in «نور»'s greeting; «شهادتي» (lib/screens/kids_certificate.dart) — a certificate with the name, stars and level, shared or saved to the gallery as an image; «مهامي اليوم», a daily reward chart of six small deeds (Store kidsTasks, last 60 days) with this week's «sunny days» — a day with all six done earns a star (Store kidsSunny).
- «اختر الدعاء المناسب» (kids game, kids_games.dart DuaMatchGame): a moment of the day from the children's du'as and three du'as to choose from, with the meaning after answering.
- «تحدي العائلة» (/family-quiz, lib/screens/family_quiz.dart, Store familyNames): 2–4 players take turns on one phone, questions from the children's quiz, a mix, or any quiz topic, live scoreboard and a podium; linked from the quiz screen, the kids games and search.
- kids.json grown: du'as 30 → 40 (wind, pain, a bad dream, after salam, iftar, kaffarat al-majlis…), manners 22 → 32 (visiting the sick, not finding fault with food, drinking, the guest, seeking knowledge, sleep…), quiz 40 → 60 — every hadith checked against the editions.
- Tiles (widgets/ui.dart Tile/TileGrid): every tile has the same shape — the icon at a fixed spot on top and a label box exactly two lines tall — so icons and labels line up across the grid on small phones and large text; an incomplete last row is centred. Longest labels shortened (الأربعون النووية، أدعية القرآن، فضائل السور، دليل الصلاة، دروس صوتية).
- The version number is shown in Latin digits (an Arabic-Indic «٠» after a dot read as part of the dot: «١.٢٥.٠» looked like «١.٢٥٠»).
- Celebrations elsewhere: new badges in «رحلتي» (Store seenBadges), a quiz round with ≥70%, and a right answer to «سؤال اليوم».
- Quiz bank 360 → 490 questions (new: الأربعون النووية، قصص القرآن; more on Companions, the Qur'an, prophets and seerah).
- Times keep «ص/م» on the same line as the clock (non-breaking space in `clock()`); the Friday «ساعة الإجابة» card shows its two times on two lines.
- More playful kids corner: tap «نور» and it jumps, spins, cheers and bursts into stars while its bubble moves to the next line (encouragement and short authentic sayings: «الكلمة الطيبة صدقة»، «تبسّمك في وجه أخيك لك صدقة»، «أحب الأعمال إلى الله أدومها وإن قلّ»، the palm tree for «سبحان الله العظيم وبحمده»); clouds drift across the hero's sky; the star count counts up and bounces when it grows; hub icons bob and the tiles fade in one by one; ticking a daily deed bursts into stars.
- «اجمع الحسنات» (kids game `catch`, kids_games.dart CatchGame): good deeds (prayer, Qur'an, charity, a smile, kindness to parents, honesty…) and bad ones (lying, anger — «لا تغضب», hitting, littering, backbiting, mockery) fall for 40 seconds; tap the good (+1), leave the bad (−1 with a gentle reminder why); 4 / 11 / 18 points = 1 / 2 / 3 stars.
- «نور» is painted with plain fills only (no gradient shaders) inside a RepaintBoundary — the gradient version crashed the Android emulator's GPU when the kids corner opened.
- Even grids on small phones / large text: kids «مهامي اليوم» tiles share a two-line label box (shorter labels), hub and game card titles stay on one line (scale down instead of wrapping), the level line in the kids hero fits one line, the fasting calendar's weekday names and day cells scale down instead of wrapping, and the podcast section tiles grow with the text size instead of clipping.

## New in v1.24.0 (Flutter only)

- «دعواتي» (/my-duas, lib/screens/my_duas.dart, Store myDuas): the user's own du'a list by category (self, parents, family, sick, deceased, Ummah, needs), «دعوت بها» counter, mark «استُجيبت» with the date (separate tab), «جلسة دعاء» (one du'a per page, «آمين» counts it), comprehensive Qur'an/Sunnah du'as to add, a daily «مواطن الإجابة» hint linking to the du'a guide. `addToMyDuas()` lets other screens add to it.
- «آيات لمشاعرك» (/feelings?f=id, lib/screens/feelings.dart + assets/data/feelings.json): pick a feeling → ayat (from quran.json), authentic hadith, du'as (copy / add to «دعواتي»), Sunnah steps; home strip «كيف حالك الآن؟».
- «قصص الصحابة» (/sahaba, lib/screens/sahaba.dart + assets/data/sahaba.json): the ten promised Paradise, other Companions and women Companions; search, filter, read ticks (Store sahabaRead). Reuses ProphetScreen (now takes readKey / colours / footer).
- «ركن الطفل المسلم» (/kids, lib/screens/kids.dart + assets/data/kids.json): du'as with simple meanings, manners, first surahs (open in the Mushaf), pillars of Islam and iman, a 10-question quiz; stars for what the child learnt (Store kidsStars).
- «محاسبة النفس» (/muhasaba, lib/screens/muhasaba.dart, Store muhasaba): nightly 15-point review (with Allah / oneself / people), today or yesterday, «ماذا أُحسّن غدًا؟» note, 7-day bars, streak.
- «بطاقات التهنئة والدعاء» (/greetings, lib/screens/greetings.dart): 13 greetings/du'as for Ramadan, Eid, marriage, newborn, the sick, condolence, travel, thanks, success, exams, Friday — only what is reported from the Sunnah/Salaf, with sources; optional recipient name; shared through the share-card designer.
- «قصص القرآن» (/quran-stories, lib/screens/quran_stories.dart + assets/data/quran_stories.json): Qur'anic stories beyond the prophets' lives, in the shared story page (Store qStoriesRead).
- «فضائل السور والآيات» (/surah-virtues, same file + assets/data/surah_virtues.json): authentic virtues with «اقرأها في المصحف», and a tab of popular virtues that are not authentic.
- «الأربعون النووية مع شرح ميسّر» (/nawawi, lib/screens/nawawi.dart + assets/data/nawawi_sharh.json): each hadith with narrator, source, difficult words, explanation and lessons; «حفظته» ticks (Store nawawiHifz), copy and share as image.
- «سؤال اليوم» on home (lib/widgets/daily_question.dart): one quiz question per day answered in place, running score (Store dailyQ).
- Quran tab tiles: قصص القرآن، فضائل السور، آيات لمشاعرك. Home: «دعواتي» in «ابدأ يومك», Companions and kids in the learning tiles. More: «عن التطبيق» tile dropped (the card under الإعدادات stays).
- Fasting guide du'a cards are titled from the data (the second is the guest's du'a, not the iftar du'a).
- Universal search and «أقسام التطبيق» know all of the above.
- «سنن يوم الجمعة» (/jumuah, lib/screens/jumuah.dart + assets/data/jumuah.json, Store jumuah per Friday): the day's virtue, 10 Sunnah acts with their evidence and a tick each, «ساعة الإجابة» with that Friday's Asr–Maghrib times and a live countdown, Kahf in the Mushaf, salawat, the Imam's readings, the warning hadith; home card on Friday (and Thursday evening); «رحلتي» badge «مُعظِّم الجمعة».
- «الأحاديث القدسية» (/qudsi, same screens as the Nawawi forty via `HadithSet`, assets/data/qudsi.json, Store qudsiHifz): words, explanation, lessons, memorisation; card in كتب الحديث, tile in المزيد, universal search, badge «قال الله تعالى».
- Quiz: new topics «الأربعون النووية» and «قصص القرآن», more questions on Companions, surah virtues, prophets and seerah — all built from the app's verified data files.
- Spacing & responsiveness: one 12 px gap between cards everywhere; tiles in a row share one height; chip counts drawn as badges (an Arabic-Indic number beside «·» read as an extra zero: «لوالديك · ١٥» looked like «١٥٠»); «·» next to numbers became «،» app-wide; chip bars grow with large text; bottom-tab labels shrink instead of being cut; on tablets / landscape the pages keep a 720 px reading column (`_Readable` in main.dart). Du'a page for the deceased: balanced card padding, equal-height library cards, «لم تدعُ له بعد» instead of «٠ مرات».
- Quran surah list: «لها فضل ثابت» badge on surahs with a whole-surah virtue (opens «فضائل السور»). Nawawi hadith page: «سمّع لنفسك» hides the text after its opening words until «اكشف النص». Hadith books screen links to the Nawawi explanation.

## New in v1.23.0 (Flutter only)

- Dark theme for the whole app (settings «المظهر»: تلقائي / فاتح / داكن, follows the phone by default; lib/services/appearance.dart, colours in lib/theme.dart are light/dark getters). The Mushaf opens in its night look on the dark theme until a look is picked.
- App-wide text size (صغير / عادي / كبير / كبير جدًا) on top of the phone setting.
- Loading screens show pulsing placeholder cards (LoadingPage / Skeleton in widgets/ui.dart) instead of a spinner.
- «صيام التطوع» (/fasting, lib/screens/fasting.dart + assets/data/fasting.json): upcoming sunnah fasts with dates, a month calendar to log fasts (Store fastLog), kinds and virtues, days not to fast, rulings and manners; home card when today/tomorrow is a sunnah fast.
- «قصص الأنبياء» (/prophets, lib/screens/prophets.dart + assets/data/prophets.json): the 25 prophets, read ticks (Store prophetsRead).
- «السيرة النبوية» (/seerah, lib/screens/seerah.dart + assets/data/seerah.json): timeline by phase with the Prophet's ﷺ age, profile, Mothers of the Believers, children, ghazawat.
- «أعمال بأجور عظيمة» grown (deeds.json), with search and «عمل اليوم».
- Universal search also finds prophets' stories, seerah events, deeds and fasts.
- Quran tab, adhkar tab and the home learning tiles use the same gradient icons as the rest of the app.

## New in v1.22.0 (Flutter only)

| Area | Flutter | Notes |
|---|---|---|
| Prayer calculation «طريقة حساب المواقيت» | `services/prayer.dart` (`PrayerCalc`, `calcMethods`, `methodName`), `screens/prayer_times.dart` (`PrayerCalcScreen`, `/prayer-calc`) | Auto (country's official method, as before) or 11 Sunni methods by hand; Asr majority/Hanafi; ±30 min per prayer. Stored as `prayerCalc`, loaded by `Prayer.city()` so every screen, the adhan scheduler and the widget use it; changes bump `Prayer.changed` and re-sync notifications. Link in Settings. |
| Prayer times «مواقيت الصلاة» | `screens/prayer_times.dart` (`/prayer-times`, `/imsakiya`) | Today with the next prayer marked; imsak, duha (from–to), middle and last third of the night; the three times voluntary prayer is not allowed (with the qada note). Month table (Fridays tinted, today marked, prev/next month) and Ramadan imsakiya (this or next Ramadan, Umm al-Qura + Hijri offset); share as text. Home hero pill opens it. |
| Nearby mosques «المساجد القريبة» | `screens/mosques.dart` (`/mosques`) | OpenStreetMap Overpass (two servers), 2 → 6 → 20 km until ≥5 found; distance, direction arrow, «جامع» tag; tap = map app (geo:), walk directions = Google Maps link. Falls back to the city centre without location permission. ODbL credit on screen and in «عن التطبيق». |
| Home-screen widget | `android/.../PrayerWidget.kt`, `res/layout/prayer_widget.xml`, `services/home_widget.dart` | Next prayer, live countdown (Chronometer), the day's five times, Hijri date, city; tap opens the app. The app writes 30 days of times to `flutter.widgetData` on start, on resume and when the place/method changes (`sadaqa/widget` channel); the widget wakes itself (RTC alarm) at each prayer. |
| Umrah & Hajj guide «دليل العمرة والحج» | `screens/manasik.dart` (`/manasik`), `assets/data/manasik.json` | Umrah step by step, Hajj (tamattu') day by day, ihram prohibitions, visiting the Prophet's ﷺ mosque; adhkar with sources, copy button, notes where scholars differ. |
| Names of Allah | `screens/misc.dart`, `assets/data/asma.json` (`EVIDENCE`) | An ayah naming Allah by the name (74 of 99; the rest are known from the Sunnah), copied from quran.json. |
| Hadith search paging | `screens/hadith.dart`, server `GET /api/hadith/search?offset=` | «عرض المزيد من النتائج» loads the next 50 (server keeps up to 400 per answer). |
| Data | `quiz.json` | Quiz questions 225 → 360 (40 per topic). |

## New in v1.50.0 (app and web): nine tools computed from what the app already holds

All six are computed from what the app already holds (the tracker log, the mushaf, the names and the glossary): no new religious text was added.

- **«خريطة صلاتي»** (/prayer-map, `screens/life_tools.dart` `PrayerMapScreen`; web `app/prayer-map.tsx`): the last eighteen weeks as a grid of days, darker the more prayers were logged in «متابعة العبادات».
  - Whole weeks from a Saturday up to today; tap a day to see its five prayers (and which were in congregation).
  - «نصيب كل صلاة»: each prayer's share, counted from the first logged day in the window, so days before the user started are not held against them.
  - The prayer logged least is named only after a week of logging, and only when it really is behind the best.
  - The counting is `prayerMap` (app and web `src/lifeTools.ts`). «متابعة العبادات» has a «خريطة صلاتي» button.
- **«عمري بالهجري»** (/hijri-age, `HijriAgeScreen`; web `app/hijri-age.tsx`): the birth date in Hijri, the age on both calendars, the days, Ramadans and Fridays lived, and the day the next Hijri year is complete.
  - Umm al-Qura calendar, 1938 to today. The app uses a date picker; the web has three number boxes (Arabic digits are accepted).
  - The date is kept on the device only (`birthDate`), and «امسح تاريخ ميلادي» removes it.
  - The counting is `hijriAge`. «محوّل التاريخ» has a «عمري بالهجري» button.
- **«اختبار الأسماء الحسنى»** (/names-quiz, `NamesQuizScreen`; web `app/names-quiz.tsx`): ten questions from the app's own list of names and meanings: the meaning of a name, or the name for a meaning.
  - Names of one root («الغفار»/«الغفور», «القادر»/«المقتدر») are never offered against each other (`namesClose`).
  - After an answer, the evidence ayah is shown when the list has one.
  - It reuses the surah quiz page (`QuizPage`, now public; web `SurahQuiz`), with a new `wrapOptions` so long meanings wrap instead of shrinking.
  - «أسماء الله الحسنى» has an «اختبر نفسك في الأسماء» button.
- **«خريطة عاداتي»** (/habit-map, `screens/extra_tools.dart` `HabitMapScreen`; web `app/habit-map.tsx`): one of the nine habits of «متابعة العبادات» over the last eighteen weeks.
  - The run of days up to today (a day not over yet does not break it) and the longest run in the whole log.
  - «عاداتك كلها» compares the nine habits; tapping one shows its map. The chosen habit is remembered (`habitMapHabit`).
  - The counting is `habitMap` (web `src/extraTools.ts`). «متابعة العبادات» has a «خريطة عاداتي» button.
  - The grid of days is one widget for both maps: `DayGrid` (`life_tools.dart`; web `src/components/DayGrid.tsx`).
- **«اختبار المصطلحات»** (/glossary-quiz, `GlossaryQuizScreen`; web `app/glossary-quiz.tsx`): ten questions from «معجم المصطلحات الشرعية»: the meaning of a term, or the term for a meaning.
  - The wrong options come from the same field first. Terms that hold each other («التوحيد»/«توحيد الربوبية») are never offered together (`termsClose`).
  - A meaning that names its own term is only asked the other way round.
  - «معجم المصطلحات» has an «اختبر نفسك في المصطلحات» button.
- **«رتّب الآيات»** (/ayah-order, `AyahOrderScreen`; web `app/ayah-order.tsx`): four ayahs that follow each other in one surah, shuffled; tap them in their order in the mushaf.
  - «جزء عمّ» or «كل المصحف» (remembered in `ayahOrderAmma`). The surah is named above the cards.
  - A wrong tap turns the card red and counts a mistake. Once done, the ayahs are shown in order with their numbers, and «افتحها في المصحف» opens their page.
  - The best run of rounds without a mistake is kept (`ayahOrderBest`).
  - `pickRun` only takes four different ayahs, and prefers short ones (110 letters at most).
- The six are in «المزيد» and in search (`searchPlaces`, web `src/search.ts`). «رتّب الآيات» is not on the Quran tab, to keep its rows full.
- **Tests.** `test/extra_tools_test.dart` (13): the habit runs, a hundred glossary rounds, 300 ayah runs checked against the mushaf, routes and search entries, and the three screens in both themes (a round of «رتّب الآيات» with a mistake, then one without). `test/life_tools_test.dart` (16): the map's counts, span and weakest prayer; the age of someone born 1 January 2000 and 300 random birth dates; a hundred quiz rounds; routes and search entries; the three screens in both themes. On the web: `tsc`, lint, and a contrast audit of the new and edited pages in both themes.
- **«حصاد الشهر»** (/month-report, `screens/review_tools.dart` `MonthReportScreen`; web `app/month-report.tsx`): a month of the tracker log and the reading log.
  - The share of the month's prayers that were logged, full days, prayers in congregation, each prayer's days, each habit's days, and the pages read.
  - The month we are in is counted up to today; a past month whole. «الشهر السابق»/«الشهر التالي» (`PrevNextBar`) go from the first logged month to this one.
  - The hero compares the prayers' share with the month before. Habit day counts are only compared between whole months (nine days against thirty would be unfair), so the month we are in shows none.
  - The reading log keeps 120 days, and the screen says so. Nothing is stored: `monthReport` and `firstLoggedMonth` (web `src/reviewTools.ts`) count from the logs each time.
  - «تقريري الأسبوعي» has a «حصاد الشهر» button, and the other way round.
- **«رتّب أحداث السيرة»** (/seerah-order, `SeerahOrderScreen`; web `app/seerah-order.tsx`): four of the 64 events of the Seerah timeline, shuffled; tap them from the earliest to the latest.
  - The order is the order of `seerah.json` itself. `pickEvents` leaves at least one event between each two, since neighbours can be days apart.
  - A wrong tap turns the card red and counts a mistake. Once done, each event shows its date (`when`) from the same file, and «افتح السيرة النبوية» opens the timeline.
  - The best run of rounds without a mistake is kept (`seerahOrderBest`). «السيرة النبوية» has a «رتّب أحداث السيرة» button.
- **«الكلمة الناقصة»** (/missing-word, `MissingWordScreen`; web `app/missing-word.tsx`): ten ayahs, each with one word left out (shown as five dots) and four words to choose from.
  - The word asked about has three letters or more and is found once in its ayah. The three wrong words are from the same surah and not in that ayah (`missingWordQuestions`).
  - «جزء عمّ» or «كل المصحف» (remembered in `missingWordAmma`), each with its own best score. After an answer the whole ayah is shown.
  - It reuses the quiz page: `QuizPage` takes a new optional `top` widget for the chips; on the web a `ChipBar` sits above `SurahQuiz`.
- The three are in «المزيد» and in search. **Tests.** `test/review_tools_test.dart` (13): the month's counts (this month, a past one, a coming one, a leap February), 300 event picks, a hundred rounds of missing words checked against the mushaf, routes and search entries, and the three screens in both themes. Full suite: 513.

## New in v1.51.0 (app and web): thirty-eight more tools from what the app already holds, and a softer look

No new religious text was added: the ayahs are the mushaf's, the descriptions are the titles the app's own stories already give.

- **«الآية التالية»** (/next-ayah, `screens/study_tools.dart` `NextAyahScreen`; web `app/next-ayah.tsx`): ten ayahs, each asking which ayah follows it, with four ayahs of the same surah to choose from.
  - The ayah asked about is found once in its surah: an ayah repeated in a surah (الرحمن, المرسلات) has more than one ayah after it, so it is never asked.
  - The wrong options are the nearest other ayahs of the surah (three of the six nearest), which is where a slip of memory lands. Ayahs longer than 120 letters are left out.
  - «جزء عمّ» or «كل المصحف» (`nextAyahAmma`), each with its own best score. After an answer the ayah's number is shown.
  - The chips and the quiz are one widget shared with «الكلمة الناقصة»: `ScopedAyahQuiz` (`review_tools.dart`; web `src/components/ScopedAyahQuiz.tsx`). Options that are whole ayahs wrap in the mushaf font (`quranOptions` with `wrapOptions`).
- **«مَن هو؟»** (/who-is, `WhoIsScreen`; web `app/who-is.tsx`): ten questions, each a description («خليل الرحمن», «سيف الله المسلول») and four names; «الأنبياء» or «الصحابة».
  - The descriptions are the `title` of each story in `prophets.json` and `sahaba.json`; after an answer the story's `summary` is shown.
  - `whoSkip` (web `WHO_SKIP`): ten whose title would fit more than one of them are never asked about (Idris and Yusuf are both «الصِّدّيق», Dawud was a prophet and a king as Sulayman was, and so on). They still appear as wrong options.
  - `whoApart`: Ibrahim and the Prophet ﷺ are never offered against each other, since he ﷺ said Allah took him as a khalil too.
  - Women companions are offered against women, men against men. The question only goes from the description to the name: the other way round would ask which of several true descriptions fits best.
  - «قصص الأنبياء» and «قصص الصحابة» each have an «اختبار: مَن هو؟» button (the web's opens /who-is?g=sahaba).
- **«حصاد السنة»** (/year-report, `YearReportScreen`; web `app/year-report.tsx`): the twelve months of a year beside each other.
  - The share of the year's prayers that were logged, full days, prayers in congregation, the best month, a bar for each month, and each habit's days in the year.
  - Tapping a month opens its «حصاد الشهر» (`MonthReportScreen(year, month)`; web /month-report?y=2026&m=11). «حصاد الشهر» has a «حصاد السنة» button.
  - «السنة السابقة»/«السنة التالية» go from the first logged year to this one. Pages read are not shown: the reading log keeps 120 days only.
  - The counting is `yearReport` (web `src/studyTools.ts`), twelve `monthReport`s.
- The three are in «المزيد» and in search. **Tests.** `test/study_tools_test.dart` (13): a hundred rounds of next ayahs checked against the mushaf, the people lists and a hundred rounds of «مَن هو؟», the year's counts, routes and search entries, and the three screens in both themes. Full suite: 532.
- **«أرقامي القياسية»** (/records, `screens/record_tools.dart` `RecordsScreen`; web `app/records.tsx`): the user's own bests, counted from the tracker log and the reading log each time.
  - The longest run of days with all five prayers and when it ended, the run up to today (a today not complete yet does not break it), the longest Fajr run, and the best month (months with a week or more counted).
  - The habit with the longest run, the habit logged on most days, and the day with most pages read (among the 120 days the reading log keeps).
  - Totals start at the first day with something logged. Of two equal runs the later one is shown.
  - The counting is `records`, `longestRun`, `currentRun` (web `src/recordTools.ts`). «متابعة العبادات» has an «أرقامي القياسية» button.
- **«وصّل»** (/match, `MatchScreen`; web `app/match.tsx`): five pairs in two columns; tap a card, then the card that goes with it.
  - Three sets (remembered in `matchSet`): the names of Allah and their meanings, surahs and their first ayahs, and the titles of the prophets and companions.
  - Names of one root are never in the same round (`namesClose`). A surah is only offered when its first ayah is its alone (not «الٓمٓ», «حمٓ») and is not its own name («طه»). The titles are the ones «مَن هو؟» asks about.
  - A wrong pair turns both cards red and counts a mistake. The best run of rounds without a mistake is kept (`matchBest`).
- **«اختباراتي»** (/my-quizzes, `MyQuizzesScreen`; web `app/my-quizzes.tsx`): the eleven quizzes and games in one place, each with its best score, read from the keys the quizzes already keep.
  - A score out of ten, a run of rounds without a mistake, or a bare number (`BestKind`). A quiz with two scopes shows the better of its two scores.
  - The list is `quizEntries` (web `QUIZ_ENTRIES`): add a new quiz there.
- The three are in «المزيد» and in search. **Tests.** `test/record_tools_test.dart` (17): the runs and totals, an empty log, the three sets of pairs, 300 rounds of each, the quiz list, routes and search entries, and the three screens in both themes. Full suite: 555.
- **«بطاقات المراجعة»** (/flashcards, `screens/revise_tools.dart` `FlashcardsScreen`; web `app/flashcards.tsx`): a card shows a name or a term; turn it, then «أعرفها» or «أراجعها لاحقًا».
  - Three decks (remembered in `flashDeck`): the 99 names with their meanings, the 342 terms of the glossary, and the 57 prophets and companions with their title and summary.
  - The cards known are kept per deck in `flashKnown`, so a deck is picked up where it was left; «ابدأ من جديد» empties the deck's list. A card sent back goes to the end of the queue.
  - The decks are `nameCards`, `glossaryCards`, `peopleCards`; the queue is `flashQueue` (web `src/reviseTools.ts`).
- **«اختبر ما قرأت»** (/read-quiz, `ReadQuizScreen`; web `app/read-quiz.tsx`): up to ten questions from the mushaf pages the reading log (`pagesRead`) says were read today, or in the last seven days (`readQuizWeek`).
  - Two kinds by turns: a word left out of an ayah, or the ayah that follows. Each ayah is asked the kind there is less of so far, and the other kind when that one does not suit it.
  - For this the two older quizzes were split: `missingWordAt(surah, ayah)` and `nextAyahAt(surah, ayah)` build one question (or null), and the ten-question makers call them.
  - With no pages read the screen says so and offers «افتح المصحف». The best score is `readQuizBest`; the quiz is in «اختباراتي» (twelve entries now).
- **«أخطائي»** (/mistakes, `MistakesScreen`; web `app/mistakes.tsx`): every question answered wrongly in a `QuizPage` quiz (web `SurahQuiz`) is kept with its right answer.
  - Store `quizMistakes`: the newest 60, each once (`services/mistakes.dart`; web `src/mistakes.ts`), with the title of the quiz it came from. `QuizPage` got `logMistakes` and `onRight`; the web's `SurahQuiz` got a required `title`.
  - «اختبرني فيها» asks ten of them with their options shuffled. A right answer there takes the question out of the list; a wrong one is not added again. A question can also be removed by hand, or all cleared.
  - Not kept: mistakes in the games that are not `QuizPage` («وصّل», «رتّب الآيات», «رتّب أحداث السيرة», the mutashabihat and tajweed quizzes).
- The three are in «المزيد» and in search; «اختباراتي» has buttons to «أخطائي» and «بطاقات المراجعة». **Tests.** `test/revise_tools_test.dart` (14): the three decks, the queue, the pages in scope, the ayahs on a page, a hundred rounds of questions that stay on the pages read, the mistakes store, routes and search entries, and the three screens used in both themes.
- **«الاختبار المنوّع»** (/mixed-quiz, `screens/progress_tools.dart` `MixedQuizScreen`; web `app/mixed-quiz.tsx`): ten questions, a few from each quiz, in a mixed order.
  - `mixedShare` (web `MIXED_SHARE`): two from the surahs quiz, two from the names, two from the glossary, one each from the prophets, the companions, «الكلمة الناقصة» and «الآية التالية» (both from the last juz').
  - It calls the makers of those quizzes, so their rules hold here too. Best score `mixedQuizBest`. (Named «المنوّع» because «اختبار شامل» is already the quiz of «موضوعات القرآن».)
- **«اختبر سورة»** (/surah-test, `SurahTestScreen`; web `app/surah-test.tsx`, /surah-test?s=36): up to ten questions from one surah, a word left out or the ayah that follows.
  - `surahTestQuestions` gives the surah's ayahs to `ayahQuestions` (`revise_tools.dart`; web `src/reviseTools.ts`), the same maker «اختبر ما قرأت» uses.
  - «السورة السابقة»/«السورة التالية», or «اختر سورة» for the list of 114 (a sheet in the app; a searchable list in the page on the web). The surah is remembered in `surahTestSurah`; best score `surahTestBest`.
  - Every surah gives at least one question; surahs with long ayahs give fewer than ten (ayahs over 140 letters are not asked): الكوثر one, الممتحنة two.
  - «بطاقات السور» has an «اختبرني في هذه السورة» button on each surah.
- **«تقدّمي في القراءة»** (/reading-progress, `ReadingProgressScreen`; web `app/reading-progress.tsx`): how much is read of each reading set, counted from the keys the sections already keep.
  - `readSets` (web `READ_SETS`): قصص الأنبياء (25), قصص الصحابة (32), قصص القرآن (20), قصص من السنة (34), الشمائل (14), أحكام التجويد (31); and the 22 books of «موضوعات القرآن» as one row.
  - `readCount` counts only ids still in the data. `nextUp` picks what to go on with: of the sets begun and not finished, the one with the least left; else the first not finished.
  - A row opens its section; the counts are read again on return.
- The three are in «المزيد» and in search; the two quizzes are in «اختباراتي» (fourteen entries now). **Tests.** `test/progress_tools_test.dart` (13): a hundred mixed rounds, every surah's questions, the read counts and `nextUp`, the sets' lists, routes and search entries, and the three screens used in both themes.
- **«صح أم خطأ»** (/true-false, `screens/game_tools.dart` `TrueFalseScreen`; web `app/true-false.tsx`): ten questions, each with an answer put forward under it, to be judged «صح» or «خطأ».
  - `claimOf` makes the statement from one of the app's own quiz questions: it puts the question's answer forward (true) or one of its wrong options (false), by chance. So what is called false is only what those quizzes already hold to be wrong; no new text.
  - `claimSources(glossary: true)`: four questions from the surahs quiz, two from the names, two from the glossary, one prophet, one companion. No question with mushaf-font options is used.
  - `SurahQuestion` got `claim` (web also `from`), drawn by `QuizPage` / `SurahQuiz` as «الجواب المعروض». After a false statement the note is «الصحيح: …».
  - A wrong judgement keeps the question behind the statement for «أخطائي», with its four options (`QuizPage.onWrong`; web `SurahQuiz` `onWrong`), not the statement. Best score `trueFalseBest`.
- **«سباق الدقيقة»** (/minute-race, `MinuteRaceScreen`; web `app/minute-race.tsx`): as many statements as can be judged in sixty seconds.
  - The same statements, without the glossary (definitions are long to read against a clock): forty sources a batch, a new batch when they run out.
  - The time left, a bar that turns red in the last ten seconds, the count of right judgements, and whether the last judgement was right.
  - When the time is up: right out of judged, the best count (`minuteRaceBest`, a bare number in «اختباراتي»), and a card for each wrong judgement with the right answer. Wrong judgements go to «أخطائي» too.
  - The app's screen takes `seconds` and `random` for tests.
- **«رتّب السور»** (/surah-order, `SurahOrderScreen`; web `app/surah-order.tsx`): four surahs, shuffled; tap them in the order they come in the mushaf.
  - Like «رتّب أحداث السيرة»: a wrong tap turns the card red and counts a mistake; when done each surah shows its number. The best run of rounds without a mistake is kept (`surahOrderBest`).
  - `pickSurahs` (web `src/gameTools.ts`) picks any four of the 114.
- The three are in «المزيد» and in search, and in «اختباراتي» (seventeen entries now). **Tests.** `test/game_tools_test.dart` (10): sixty rounds of statements checked against their questions (true and false about as often), the race's sources, three hundred rounds of surahs, routes, search and quiz entries, and the three screens in both themes. Full suite: 610.
  - The older test «اختبار السور counts a right answer» failed once in a full run: on a short surface a long first ayah left the options outside what the list builds. Its surface is tall now.
- **«مِن أي سورة؟»** (/which-surah, `screens/daily_tools.dart` `WhichSurahScreen`; web `app/which-surah.tsx`): ten ayahs of ten surahs, each asking which surah it is from.
  - `whichSurahAt` asks only an ayah whose words are found once in the whole mushaf (`ayahCounts`, letters only): the same words in two surahs would have two answers. Ayahs over 140 letters are left out.
  - The three other surahs are of the eight nearest in the mushaf (`nearSurahs`). «جزء عمّ» or «كل المصحف» (`whichSurahAmma`) through `ScopedAyahQuiz`; in the last juz' the options are from it too. Best `whichSurahBest` / `whichSurahBestAmma`.
- **«تحدي اليوم»** (/daily-challenge, `DailyChallengeScreen`; web `app/daily-challenge.tsx`): five questions a day, the first five of `mixedQuestions`.
  - The day's questions are made once and kept with the answers given so far (`dailyChallenge`: `d`, `qs` in the shape «أخطائي» keeps, `picks`), so the day is the same on every opening, goes on from where it was left, and cannot be played again once done.
  - Done: the score, each question with the answer given (and the right one when wrong), and the days: `dailyChallengeRun` (`last`, `run`, `best`, `days`). `runAfter` adds a day to the run when yesterday was done, else starts at one; `runNow` still counts the run the day after. `dailyChallengeBest` is the longest run, for «اختباراتي» (`BestKind.days`, «أطول سلسلة أيام»).
  - A wrong answer goes to «أخطائي». The question box and its options are now a widget of their own, `QuestionView` (`surah_tools.dart`; web exported from `SurahQuiz.tsx`), used by `QuizPage` and here.
- **«احزر السورة»** (/guess-surah, `GuessSurahScreen`; web `app/guess-surah.tsx`): a surah described one clue at a time, to be guessed from four surahs near each other.
  - `surahClues`: the number of its ayahs, the juz' it starts in, the mushaf page it starts on, the surah it comes after. All counted from the mushaf.
  - `guessPoints`: four points with one clue, one with all four; a wrong guess earns nothing and names the surah. Five surahs a game (twenty points); best `guessSurahBest`.
- The three are in «المزيد» and in search, and in «اختباراتي» (twenty entries now). **Tests.** `test/daily_tools_test.dart` (14): a hundred rounds of each scope with every ayah checked to be in its surah and nowhere else, repeated ayahs refused, the days in a row across months, the clues of all 114 surahs, the surahs offered, routes, search and quiz entries, and the three screens in both themes (the challenge over four days). Full suite: 630.
- **«خاتمة الآية»** (/ayah-ending, `screens/routine_tools.dart` `AyahEndingScreen`; web `app/ayah-ending.tsx`, `src/routineTools.ts`): ten ayahs, each shown without its ending, with four endings to choose from.
  - `ayahHalves` cuts an ayah at a word (four words or more; with an odd number the opening has the one more; a stop mark stays with the opening). Ayahs over 140 letters are left out.
  - `ayahEndingAt` refuses an ayah when another ayah of its surah opens with the same words (it would have two endings). The three wrong endings are of the six nearest suitable ayahs of the same surah, each different from the answer.
  - «جزء عمّ» or «كل المصحف» (`ayahEndingAmma`) through `ScopedAyahQuiz`; best `ayahEndingBest` / `ayahEndingBestAmma`. A wrong answer goes to «أخطائي».
- **The quiz log** (`services/quiz_log.dart` `QuizLog`; web `src/quizLog.ts`): storage `quizLog`, date → `n` quizzes finished, `q` questions answered, `r` answered right, `t` the quizzes' titles (each once). The newest 90 days are kept.
  - Written when a `QuizPage` round ends (web `SurahQuiz`), when «تحدي اليوم» is completed and when «سباق الدقيقة» ends with at least one answer. The matching and ordering games and «احزر السورة» are not counted.
- **«سجلّ الاختبارات»** (/quiz-activity, `QuizActivityScreen`; web `app/quiz-activity.tsx`): the last seven days as bars (the bar is the questions answered, its filled part those answered right), the quizzes finished today, and the totals of the days kept with the busiest day.
  - `activityOf(log, now)`; of two equally busy days the later one is shown. Nothing was counted before this version, so the log starts empty.
- **«مراجعتي اليوم»** (/today-review, `TodayReviewScreen`; web `app/today-review.tsx`): four steps for the day, each ticked once done today: «تحدي اليوم», «أخطائي», «اختبر ما قرأت», «الاختبار المنوّع».
  - `reviewSteps`: the challenge is done when today's kept challenge has all its answers; «أخطائي» when nothing is kept or a review round was finished today; the other two when their quiz is in today's log (by title, so the titles 'مراجعة أخطائي', 'اختبر ما قرأت', 'الاختبار المنوّع' must stay as they are, or change here too).
  - Opening a step and coming back reads the day again.
- The three are in «المزيد» and in search; «خاتمة الآية» is in «اختباراتي» (twenty-one entries now), which also has buttons to «مراجعتي اليوم» and «سجلّ الاختبارات». **Tests.** `test/routine_tools_test.dart` (15): the halves, a hundred rounds of each scope with every opening and ending checked against the mushaf, the log's counts and its ninety days, the week and totals, what makes each step done, routes and entries, and the three screens in both themes (a whole quiz answered right and found in the log; a step done after coming back).
- **«متى أختم؟»** (/khatma-forecast, `screens/insight_tools.dart` `KhatmaForecastScreen`; web `app/khatma-forecast.tsx`, `src/insightTools.ts`): the mushaf pages left to read and when they end.
  - `forecastOf`: pages read are the different pages in the reading log (`pagesRead`, 120 days); the pace is the pages logged in the last 7 and the last 30 days. `daysToFinish` rounds up with whole numbers (no fractions, so the app and the site agree).
  - A pace that would show as nothing reads «أقل من ٠٫١» (`paceLabel`); an end more than three years away (`forecastLimit`) is said so, with no date.
  - `pagesPerDay`: the pages a day that end the rest in 30, 60 or 90 days. With every page read, only the hero is shown.
- **«قراءتي بالسور»** (/surah-progress, `SurahProgressScreen`; web `app/surah-progress.tsx`): the 114 surahs, each with the pages read of the pages it lies on (`surahProgress`), filtered by «الكل / ناقصة / مكتملة / لم تبدأ».
  - A surah is complete when all its pages are in the log; short surahs share a page, so one page can complete several. Tapping a surah opens the mushaf at its first page not read.
- **«أيامي في الأسبوع»** (/week-pattern, `WeekPatternScreen`; web `app/week-pattern.tsx`): the average of each day of the week over the last eight weeks (`weekdayPattern`, Saturday first), for prayers logged, mushaf pages, habits done and quiz questions answered (`weekValue`).
  - The highest day is named and its bar is gold; the lowest is shown unless all days are equal (`weekdayEnds`, the first of equals). The tasbih is not a measure: the site keeps no daily tasbih count.
- The three are in «المزيد» and in search. **Tests.** `test/insight_tools_test.dart` (13): the log's cleaning, the pace and the rounding, the surahs against the mushaf's pages, the fifty-six days, each measure, routes and search, and the three screens in both themes (empty, with reading, a page only, every page read; the filters; the best day of three measures).
- **«أهداف الأسبوع»** (/week-goals, `screens/journal_tools.dart` `WeekGoalsScreen`; web `app/week-goals.tsx`, `src/journalTools.ts`): four goals from Saturday to Friday: prayers logged, mushaf pages, habits done, quiz questions.
  - The person picks each target from a few offered ones (`goalKinds`; storage `weekGoals` {prayers, pages, habits, quiz}; a kept value that is not offered falls back to the starting one). Nothing is ticked by hand: `goalProgress` counts the week so far and the week before from the same logs as «أيامي في الأسبوع» (`weekValue`).
  - Under each bar: what is left and the share of a day up to Friday; the share is left out when a day cannot carry it (`dayMax`: five prayers, nine habits), so the page never asks for twelve prayers a day.
- **«سجلّ يومي»** (/day-log, `DayLogScreen`; web `app/day-log.tsx`, `?d=2026-12-01` opens on a day): everything logged on one day: each prayer (not logged / prayed / in congregation), the habits done, the mushaf pages as runs («١ إلى ٣، ٧», `rangesLabel`), and the quizzes of the quiz log.
  - `PrevNextBar` moves a day back or forth; today has no day after it, and a day in the future opens on today. Read-only: logging stays in «متابعة العبادات».
- **«يوميات القراءة»** (/reading-log, `ReadingLogScreen`; web `app/reading-log.tsx`): every day with pages read in the kept log (120 days), newest first, under its month with the month's total; a day opens «سجلّ يومي» on it.
- The three are in «المزيد» and in search. **Tests.** `test/journal_tools_test.dart` (13): the runs of pages, the week's start and days left across a month's start, the targets, the progress and the days it asks about, the line under the bar, a day's log, the days read, routes and search, and the three screens in both themes (a target picked and kept; a day back and forth; a day opened from the list).
- **«اختبار مخصّص»** (/custom-quiz, `screens/custom_tools.dart` `CustomQuizScreen`; web `app/custom-quiz.tsx`, `src/customTools.ts`): the person picks what the questions are about (seven sources: the surahs, the names, the glossary, the prophets, the companions, the missing word, the next ayah), how many (5, 10, 15 or 20), and for the two ayah sources the last juz' or the whole mushaf.
  - `customQuestions` takes the questions in turn from the picked sources' own makers (`sourceQuestions`), no question twice, so the share is as even as the count allows. No new text: every question is one the app's quizzes already ask.
  - The choices are kept (`customQuiz` {kinds, count, amma}; `customChoices` drops what is not offered). With no source picked the start button gives way to a line that asks for one. Best score under `customQuizBest`; it is in «اختباراتي» (twenty-two entries now) as a plain best, since the length varies. The app opens the shared `QuizPage`; the site runs `SurahQuiz` in the page with «غيّر الاختيارات» under it.
- **«أسابيعي الثمانية»** (/week-trend, `WeekTrendScreen`; web `app/week-trend.tsx`): what each of the last eight weeks (Saturday to Friday) adds up to, for prayers, pages, habits or quiz questions (`weekTotals` over `weekValue`), a bar a week, the highest in gold; the hero sets this week so far beside the average of the seven before it.
- **«أوسمة الاختبارات»** (/quiz-badges, `QuizBadgesScreen`; web `app/quiz-badges.tsx`): nine badges counted from the quiz log and the best scores (`badgeFacts`, `quizBadges`): a first quiz, 100 and 500 questions, 7 and 30 days with answers, a full ten, a day of twenty answers or more with nine in ten right, ten quizzes tried, seven days of «تحدي اليوم» in a row.
  - A badge earned is kept (`quizBadges` in storage, `earnedBadges`), since the quiz log keeps ninety days only; the others show how far along they are.
- The three are in «المزيد» and in search. **Tests.** `test/custom_tools_test.dart` (13): the kept choices, ten sound questions from every source, the asked length with no question twice over many rounds and the even share, the eight weeks and the week of today, what the badges count, a badge that stays, routes and search, and the three screens in both themes (choices kept and a five-question quiz started; the weeks beside each other; badges earned, kept, and still there once the log is gone).
- **«اختبر جزءًا»** (/juz-test, `screens/juz_tools.dart` `JuzTestScreen`; web `app/juz-test.tsx`, `src/juzTools.ts`, `?j=29` opens on a juz'): up to ten questions from one juz' (a word left out, or the ayah that follows: `juzTestQuestions` = `ayahQuestions` over `juzAyahs`), like «اختبر سورة» for a surah.
  - The juz' is picked from thirty chips or with `PrevNextBar`, and remembered (`juzTestJuz`; the last one to begin with). The line above the quiz says where the juz' starts (surah, ayah, page). Best score `juzTestBest`.
- **«في أي جزء؟»** (/which-juz, `WhichJuzScreen`; web `app/which-juz.tsx`): an ayah is shown and the juz' it is in is picked from four near each other (up to four away, in order: `juzChoices`); the note says the surah, ayah and page. Best score `whichJuzBest`.
  - Only ayahs of 40 to 160 characters whose letters come once in the mushaf are shown (`whichJuzPool`, with the `onceInMushaf` of «مِن أي سورة؟»), so an ayah repeated in several juz' is never asked.
- **«أين أخطئ؟»** (/mistake-map, `MistakeMapScreen`; web `app/mistake-map.tsx`): the kept mistakes (`quizMistakes`, the last sixty) counted by the quiz they were made in, the most first (`mistakeGroups`); a row opens its quiz when it is one of «اختباراتي», and a button opens «أخطائي».
- The three are in «المزيد» and in search; the two quizzes are in «اختباراتي» (twenty-four entries now). **Tests.** `test/juz_tools_test.dart` (13): the thirty juz' hold the 6236 ayahs once each, ten sound questions from every juz', the ayahs asked about (length, once in the mushaf, every juz' covered), the four choices over 300 rounds, the juz' of a known ayah, the mistakes by quiz, routes and search, and the three screens in both themes (a juz' back and remembered, the first and last with one side; an ayah with four juz' and its note; mistakes counted and a quiz opened from its row).
- **«اختبر محفوظي»** (/hifz-quiz, `screens/hifz_tools.dart` `HifzQuizScreen`; web `app/hifz-quiz.tsx`, `src/hifzTools.ts`): up to ten questions from the ayahs marked memorized in «الحفظ والمراجعة» (`hifz.memorized`, read by `memorizedSet`): a word left out of one, or the ayah that follows it, asked only when that ayah is memorized too (`hifzQuestions`).
  - With nothing memorized (or only ayahs too short to ask about) the page says so and opens «الحفظ والمراجعة». Best score `hifzQuizBest`; it is in «اختباراتي» (twenty-five entries now).
- **«حفظي بالأجزاء»** (/hifz-juz, `HifzJuzScreen`; web `app/hifz-juz.tsx`): the thirty juz', each with how many of its ayahs are marked memorized (`juzHifz` over `juzAyahs`), a bar, «مكتمل» for a whole one; chips show all or the ones begun; a juz' opens «اختبر جزءًا» on it.
- **«دقّتي في الاختبارات»** (/quiz-accuracy, `QuizAccuracyScreen`; web `app/quiz-accuracy.tsx`): the share of right answers in each quiz, the weakest first or the most asked (`quizAccuracy`); a row opens its quiz.
  - New kept totals: `QuizLog.add` (web `addQuizLog`) now also adds each finished quiz to `quizTotals` (title → n rounds, q asked, r right), with no ninety-day limit. The count starts from this version: earlier rounds are not in it, and the page says so.
- The three are in «المزيد» and in search. **Tests.** `test/hifz_tools_test.dart` (11): the memorized set without what is not in the mushaf, questions only from what is memorized and the next ayah only when memorized, the juz' counts, the totals kept by the quiz log and their two orders, routes and search, and the three screens in both themes (the empty state and a quiz from forty ayahs; a whole juz', a begun one and a juz' opened; the weakest first, then the most asked).
- **A softer look (both themes).** The user asked for colours that are easier on the eye and lighter. Changed at the source (`lib/theme.dart`, web `src/theme.ts`), so every screen follows:
  - Light: olive `primary` and `primaryFill` #4A5D23 → #556B2C, ink #1F2416 → #2A2F22, page #F6F1E7 → #F8F5EE, paler tints (`primarySoft`, `goldSoft`, `skySoft`, `roseSoft`, `doneTint`), hairlines and borders, softer shadows.
  - Dark: less black: page #12140F → #181B14, card #1B1E16 → #21251C, ink #ECEDE4 → #E4E6DB, with tints and borders to match.
  - Banners (`G`): the light end is unchanged (it is the limit for cream text at 4.5:1); the dark end is lifted, so banners sit lighter. `goldOnDark` is paler (#F6B897) so marks keep 3:1 on the lighter olive fill.
  - The bottom dock is a light card on the light theme (it was a deep olive bar): the picked tab is olive on a soft olive pill, the others muted. Dark theme unchanged.
  - The prayer hero's frame and the «ذكر اليوم» card are a shade lighter (`heroFrame`, `heroFrameLight`).
  - Fixed on the way: «وصية اليوم» and «سنة من سنن الله» wrote their kicker and link in gold on banners too light for it (now white); icons in dark clay on dark banners in the light theme («سبّح الآن» share button, the library cards of «أحبابنا», and on the web the stats of «رحلتك مع غَرْس») now use `goldOnDark`; the tracker's day counter on the picked day is cream.
- **«خطة الحفظ»** (/hifz-plan, `screens/plan_tools.dart` `HifzPlanScreen`; web `app/hifz-plan.tsx`, `src/planTools.ts`): a target (the whole mushaf or one juz') and 3, 5, 10 or 20 ayahs a day give what is left (`planLeft`), the days it takes (`planDays`), the day it ends (`planEnd`), and today's portion as runs of one surah (`planPortion`). Counted from `hifz.memorized`; the choice is kept in `hifzPlan` {juz, pace}.
- **«بداية الجزء»** (/juz-start, `JuzStartScreen`; web `app/juz-start.tsx`): ten of the thirty juz': the surah a juz' begins in (four near surahs), or which juz' begins in a surah (asked only of a surah one juz' begins in). Best score `juzStartBest`; it is in «اختباراتي» (twenty-six entries now).
- **«داكن ليلًا فقط»** (settings, «المظهر»): a fourth look, `themeMode: 'night'`: dark from 18:00 to 06:00 by the device's clock (`Appearance.isNight`, web `isNightHour`). The app re-checks when it is opened or resumed; the web when the page loads.
- The two screens are in «المزيد» and in search. **Tests.** `test/plan_tools_test.dart` (9): the target, what is left and the days; the portion as runs; the juz' quiz's two kinds and their right answers; the night hours and the look they give; routes and search; and the two screens in both themes. `test/contrast_test.dart` passes on every route with the new colours.

## New in v1.57.0 (app; the loader also on the web): smoother screen changes, a new loader, less lag

- **Tabs.** The tab fade was keyed by the tab, so every tap on the dock rebuilt all five tabs from scratch (each reloading its data). Now one controller fades the picked tab in over a stable `IndexedStack`; a tab is built the first time it is opened (the app starts with the home tab only), and the hidden tabs sit under `TickerMode(enabled: false)`, so their animations pause. `test/shell_tabs_test.dart` checks the tabs keep their `State` across switches (it fails with the old keyed fade).
- **Page transitions.** iPhone: the system slide again (`CupertinoPageTransitionsBuilder`, taken from `PageTransitionsTheme`'s defaults), which brings back the swipe from the edge to go back. Android: `SoftPageTransitions` is 300/250 ms, the fade ends halfway (an opaque page needs no layer after that), no scale, and the page underneath drifts 5% the other way over a `ColoredBox(C.bg)`.
- **Item entrance.** `FadeIn` shows items at once while their page is still sliding in (`route.animation` forward); the stagger plays for content that arrives later (loaded data, tabs). The rise no longer scales.
- **Loader.** `LoadingPage` (130 uses) shows `LoadingOutline`: a banner, chips and cards in outline under one band of light sweeping in the reading direction (one `ShaderMask`, one controller; it was a controller per block rebuilding every frame). It waits 150 ms before showing, so quick loads never flash it. Spinners take the olive with round ends (`progressIndicatorTheme`). Web: `src/components/Skeleton.tsx` shares one sweep across all placeholders, with the same band and wait.
- **«أسماء الله الحسنى»** builds its names a row at a time (`ListView.builder`): 1,088 elements instead of 5,230 when it opens.

## New in v1.58.0 (app and web): back where it stopped, ±10 seconds everywhere, a real lock-screen player

- **Where it stopped.** The app put the last track back on the bar when opened, but `_save()` read the place from the player before the sound had loaded (zero) and saved it over the real one, in `lastPlayed` and in the listening history: the bar showed the start, and the surah opened again from the list began at its start. Now `Player.position` / `duration` give the saved place and length until it loads (`_pending`, `_pendingDur`; the length is saved with the place, and read from the history for places saved before), `Player.resume()` loads it from there, and `Player.seek` / `skip` move it before it loads too. The bar's line and the full player's seek bar use them. `test/player_resume_test.dart` (4; the first fails with the old position).
- **Seek bar.** The full player's bar moves the numbers while dragging and seeks once on release (it was a seek per drag step).
- **Lock screen and notification.** `audio_service` directly (`_LockScreen`, a `BaseAudioHandler`), replacing `just_audio_background`: previous, −10 s, play/pause, +10 s and next (next only when there is one), a seek bar (`MediaAction.seek`), the length, and a picture: a podcast's cover (`Track.art`, https only) or the app's mark (`assets/images/icon.png` copied to the support folder). The notification's small view is −10/play/+10; Android 13+ puts ±10 beside previous/next; the iPhone gets ±10 and the bar. The audio session is configured as music (the iPhone's playback category). The home-screen widget's play button still goes through `MediaButtonReceiver`.
- **Web.** `src/audio/PlayerContext.tsx`: every recording over 3 minutes goes on from its place (talks whatever their length), `lastPlayed` puts the last one back paused after a reload (±10 and the bar work before it loads), quick ±10 taps add up (read from the live place), and the browser's media session gets the title, the mark (`public/now-playing-512.png`), play/pause, ±10, previous/next and the position (the phone's lock screen in mobile browsers). The bar shows ±10 for every recording (it was −15/+30 for podcasts only).

## New in v1.59.0 (app and web): a new player bar with «أوامر», and «ملف هذا الصوت» (repeat per recording)

- **The bar.** A floating olive card above the page (`MiniPlayer`, `lib/screens/listen.dart`): the cover (a podcast's, or the app's olive square; three bars move on a cover while it plays), the title, and a line with who it is, what repeats («🔂 ٢ من ٥») and how fast («×١٫٢٥»), or the sleep timer. Then −10 s, play/pause in a ring that fills as it plays (`_PlayRing`, its own `RepaintBoundary`), +10 s, and «⋮». Tapping the bar opens the full player; swiping it sideways goes to the next or the previous. The old hairline (`_ThinProgress`) is gone. The bar's buttons have no tooltips: the bar sits outside the navigator's Overlay, where a tooltip cannot show; screen readers get their names (`Semantics`).
- **«أوامر المشغّل»** (`showPlayerCommands`): a grid of every command: previous, next, ±10, repeat (cycles off → the list → this one), speed (cycles ×0.75 → ×2), «ملف الصوت», sleep timer, the queue, the full player, the page of what plays, share and close.
- **«ملف هذا الصوت»** (`showAudioProfile`, also in the full player's row): repeat (off, this one, the list), how many times for «كرّر هذا» (until stopped, 2, 3, 5, 7, 10, 20; «تكرار ٢ من ٥» on the bar) and speed, with a line saying what will happen. A choice made here is for this recording only and makes its «ملف»; «تذكّرها لهذا الصوت» off forgets it. Choices on the bar and in the full player stay for everything (or for the recording, when it has a «ملف»). Stored in `audioProfiles` by track id (the newest 300); the settings for everything in `playerRepeat` / `playerRepeatTimes` / `playerSpeed`. A recording takes its «ملف» when it starts (`Player._applyFor`); mushaf ayahs and adhkar clips (caller-driven) keep their own pace. `test/player_profile_test.dart` (3).
- **Web.** `src/audio/PlayerContext.tsx` gains repeat (it had none), the count, speed and the same profiles (`audioProfiles`, `playerSettings`); «كرّر القائمة» goes back to the one chosen last when the chain ends. Ayah-by-ayah tracks (`rate` set by the mushaf and memorising pages) keep their own pace and repeats. `src/audio/MiniPlayer.tsx` is the same floating card (an SVG ring), and «⋮» opens the commands with the seek bar and the times (the site has no full player), then «ملف هذا الصوت».

## New in v1.60.0 (app and web): ayat picked in the mushaf, shared as text, an image or a recited video

- **«تحديد آيات»** (mushaf, from an ayah's sheet): a tap picks or unpicks an ayah, across pages and surahs (up to 300); the bar says how many, «تحديد ما بينها» fills the gaps between the first and the last, and «مشاركة» opens the share panel. Back (or ✕) leaves picking. The sheet also has «فيديو» for one ayah.
- **«مقطع من القرآن»** (/ayah-clip, `AyahClipScreen`; web `app/ayah-clip.tsx`, `?s=&from=&to=`): a surah and a range of its ayat, with the same panel. In «المزيد», the Quran tab's tools and search.
- **The panel** (`AyatSharePanel`, web `src/components/AyatShare.tsx`): the text with ayah numbers and «[البقرة: ٢٥٥–٢٥٧]» (copy or send), an image (the share card, up to 1,400 letters), and a video: a reciter of 33 (EveryAyah's per-ayah files, credited on the panel) or none, tall (story) or square (post), four looks, and a preview. Choices are kept (`clipReciter`, `clipTheme`/`clipLook`, `clipTall`).
- **The video** (`lib/services/ayah_clip.dart`, web `src/ayahVideo.ts`): a title slide, the basmala where a surah starts (not al-Fatiha or at-Tawba), a slide per ayah shown as long as it is recited plus 0.3 s (or long enough to read it with no reciter), and the app's name. Up to 30 ayat. Android encodes it with MediaCodec (H.264 + AAC, `AyahVideo.kt`), iPhone with AVFoundation (`AyahVideoPlugin` in `AppDelegate.swift`); the web records a canvas and the recitation with MediaRecorder (MP4 where the browser can, else WebM), in real time. Share or save to the gallery (web: share or download).
- **Tests.** `test/ayah_clip_test.dart` (10): runs of ayah numbers, ranges across pages and surahs, the shared text, the slides (basmala, audio addresses, silent timings), the reciters, the route and search entry, the screen in both themes, and picking in the mushaf (pick, fill the gaps, share).

## v1.60.1 (app): the player bar sits right under the tab dock on iPhone

- With something playing, the dock still kept room for the iPhone's home bar and the player under it kept that room again (a 48-point gap). `AppFrame` (lib/main.dart) now takes the bottom inset away from the screens while the player shows, and the player has the dock's 14-point sides. `test/player_bar_layout_test.dart` (2): on a 390 × 844 iPhone with a 34-point home bar, 14 points from the dock to the player, 44 under it, the same width.

## v1.60.2 (app): the ayah video works on iPhone

- With a reciter, the iPhone video failed («تعذّر صنع الفيديو على هذا الجهاز»): the step that laid the MP3s in with AVMutableComposition and AVAssetExportSession fails on iOS 26 with AVFoundation -11800/-12780 (a silent video worked). `AyahVideoPlugin` (ios/Runner/AppDelegate.swift) now writes picture and sound with one AVAssetWriter: slides from the writer's BGRA pool on one queue, each recitation decoded to 16-bit stereo PCM at 44.1 kHz and laid at its slide's start on another, AAC out. `.github/workflows/ios-video.yml` makes three videos (silent square, al-Mu'minun 28–29 square and al-Baqara 1–3 tall, al-Minshawi) on an iPhone simulator and keeps them.
- A video that still fails is reported to «أخطاء التطبيق» with the encoder's words; error reports carry the real platform (ios-flutter) and app version.

## v1.66.0: links that open the app, and the Ramadan khatma

- `ghars://ramadan` opens the app on the Ramadan page; also khatma, seasons, plans and imsakiya (`lib/services/app_link.dart`: only these, since any web page can offer a link). App only. It is the link of the App Store in-app event «ختمة رمضان». iPhone: Info.plist and `didPushRouteInformation` in main.dart; Android: MainActivity, with Flutter's own link handling off.
- The khatma card stays on the Ramadan page (/ramadan) during Ramadan too (`RamadanKhatmaCard`; web `app/ramadan.tsx`): today's pages of the khatma being read, or a new one planned to end with the month (counted as 29 days). None is offered with fewer than three days left.

## v1.66.1 (app, Android): the reminders are planned off the main thread

- Google Play's ANR rate was 0.55 %, about 60 % of it in the notifications plugin's `cancelAllPendingNotifications`: up to 470 alarms taken down in one loop on the main thread, and each `zonedSchedule` read and wrote the whole stored list again. The plan now goes over in parts (`lib/services/plan_batch.dart`, channel `sadaqa/plan`) and `NotifPlan.kt` sets it on a background queue: only alarms no longer planned are taken down, and the list is written once. The alarms, their intents and the stored list stay the plugin's. The adhan plan (`AdhanAlarm.setPlan`) goes the same way. Where the channel does not answer (a background isolate), the plugin does it as before.
- `test/plan_batch_test.dart` (4): what is written equals what the plugin itself sends.
