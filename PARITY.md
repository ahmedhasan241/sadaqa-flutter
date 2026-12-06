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
