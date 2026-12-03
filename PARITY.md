# Flutter ↔ React Native parity checklist

Goal: every screen and feature of the React Native app (`../sadaqa`) exists in this Flutter app and behaves the same.
Status: ✅ done · 🟡 partial (what's missing is listed) · ⬜ not started

## Tabs
| RN screen | Flutter | Status |
|---|---|---|
| `(tabs)/index.tsx` Home (639 lines) | `screens/home.dart` | 🟡 next prayer, times, log prayer, ayah & nasiha of the day, shortcuts. Missing: daily carousel, season banner, challenges card, journey goals, Ramadan countdown |
| `(tabs)/quran.tsx` | `screens/quran.dart` | 🟡 continue reading, surahs, juz, search. Missing: hizb/quarters tab, bookmarks tab, Hifz/tafsir/radio shortcuts |
| `(tabs)/azkar.tsx` | `screens/azkar.dart` | 🟡 categories, Hisn link. Missing: search bar, favourites tile, "read now" badge |
| `(tabs)/deceased.tsx` | `screens/deceased.dart` | 🟡 personal list, duas, ideas. Missing: «ادع للجميع» shared list (server API + admin approval), share card |
| `(tabs)/more.tsx` | `screens/more.dart` | 🟡 links only to ported screens |

## Quran
| `mushaf.tsx` (458) | `MushafScreen` | 🟡 pages, swipe, last page. Missing: ayah sheet (tafsir/copy/share/bookmark/play), audio playback, tafsir mode, index sheet, settings |
| `quran-search.tsx` | — | ⬜ |
| `tafsir/index.tsx`, `tafsir/[page].tsx` | — | ⬜ |
| `surah/[id].tsx` (redirect) | `MushafScreen(page:)` | ✅ |
| `listen/index.tsx`, `listen/[id].tsx` reciters (383) | — | ⬜ |
| `radio.tsx` | — | ⬜ |
| `hifz/index.tsx`, `hifz/[s].tsx` (record & compare) | — | ⬜ |
| `khatma.tsx` | — | ⬜ |

## Adhkar & worship
| `azkar/[cat].tsx` | `AzkarReader` | ✅ |
| `azkar-favorites.tsx`, `azkar-search.tsx` | — | ⬜ |
| `hisn/*` | `screens/hisn.dart` | ✅ (favourites missing) |
| `tasbih.tsx` | `screens/tasbih.dart` | ✅ |
| `tracker.tsx` | `screens/tracker.dart` | ✅ |
| `prayer-guide/*` | `screens/prayer_guide.dart` | 🟡 animated prayer figure (RN `PrayerFigure`) shown as icons |
| `qibla.tsx` | `QiblaScreen` | 🟡 no live compass |

## Knowledge
| `learn/*` | `screens/learn.dart` | ✅ |
| `nasiha/*` | `NasihaScreen` | ✅ (save nasiha missing) |
| `names.tsx` | `NamesScreen` | ✅ |
| `quiz/index.tsx`, `quiz/play.tsx` | `QuizScreen` | 🟡 no topic rounds / daily question |
| `hadith/*`, `hadith-check.tsx` | — | ⬜ |
| `lessons/*`, `watch.tsx` | — | ⬜ |
| `podcasts/*` (server API, 685 sources) | — | ⬜ |

## Seasons & motivation
| `calendar.tsx`, `seasons/*`, `ramadan.tsx` | — | ⬜ |
| `challenges/*`, `journey.tsx` (badges) | — | ⬜ |
| `zakat.tsx` | — | ⬜ |

## Settings & system
| `settings.tsx` | `screens/settings.dart` | 🟡 all reminders, city, hijri offset. Missing: default reciter, challenges/seasons/streak toggles |
| `city.tsx` | city search in settings | ✅ |
| `offline.tsx` (downloads) | — | ⬜ |
| Notifications | `services/notify.dart` | ✅ adhan sticky + «صلّيت» (works with app closed), nudges, spoken adhkar, all reminders |
| Intro / onboarding, crash reporting, background refresh | — | ⬜ |

## Progress update (2026-12-03, end of session)
Done since phase 1: mushaf ayah sheet/tafsir mode/bookmarks/font size, Quran search, tafsir index,
khatma, zakat, reciters (mp3quran + QuranicAudio) + radio + mini player + background audio,
podcasts (latest/all/following/search/detail) + YouTube player + lessons, hadith books + hadith
check, hifz (repeat/hide/record), seasons + season detail, Hijri calendar, Ramadan, challenges,
journey (goals + badges), azkar favourites + search, saved nasiha, challenge/season/streak alerts.

Still left: salawat every-N-minutes alert, home extras (season banner, challenges card, journey
goals, Ramadan countdown), «ادع للجميع» shared list (server), offline downloads screen,
intro/onboarding, crash reporting, default reciter in settings, quiz topic rounds,
live compass for qibla, animated prayer figure; then build APK v2 and test on a phone.
