# غَرْس — rebrand, redesign and new features (v1.33.0)

## Intent

The user wants the project to stop being called «صدقة جارية» and to have its own name, logo and colors that no other app uses, plus a full redesign of the Android app (`sadaqa_flutter`) and the web (`sadaqa`), and more features. They picked the name **غَرْس** (Latin: *Ghars*) on 2026-12-07.

The name comes from the authentic hadith (Bukhari 2320, Muslim 1553): a Muslim who plants something gets the reward of charity whenever a bird, a person or an animal eats from it. It says the same thing the old name said (reward that keeps going) without the old words, and it gives the brand a planting and growth theme.

## Goals

- One new identity on both platforms: the name غَرْس, a new logo, and a new olive and clay palette in light and dark.
- Everything the user sees says غَرْس: app label, page title, home header, About, share texts, intro, footer.
- A visible redesign on top of v1.32's layout: the new palette everywhere, a leaf motif instead of the star pattern on banners, a new home brand header, a new splash and intro, and a restyled dock.
- New features that fit the name: «غِراس الجنة» and «أعمالٌ يجري أجرها» (below), with a garden card on home.
- Readable text in both looks, keeping v1.32's readability rules.

## Non-goals

- No new Android application ID. It stays `com.sadaqa.sadaqa_flutter`, so installed copies update instead of installing a second app. Internal folder, repo and package names stay as they are.
- No new web address for now: sadaqa-zeta.vercel.app stays. A new domain can come later.
- No change to the server or the API.
- No rebuild of navigation or screen structure. v1.32 redesigned the layout a few hours earlier.

## Anti-goals (a failure even if it works)

- Any ayah or hadith reworded or shortened. Texts that literally contain «صدقة جارية», such as Muslim 1631, stay exactly as they are.
- Any hadith that is not authentic. Every new text needs its source and grade, checked against dorar.net or sunnah.com.
- Any drawing of a person, prophet or Companion. Icons and plants only.
- Ads, payments, donations or subscriptions of any kind.
- Text that becomes hard to read in either look.
- `CustomPainter` gradient shaders in Flutter: they crashed the emulator GPU. Use solid fills.

## Constraints (carried over)

Labels and titles stay on one line, with «عرض المزيد» for long lists. Kids games say «الرسمة». "Next" arrows point left, and «خطوة» is never used for next or previous. White text sits only on fixed deep fills. Commits list their files explicitly. Deploy and push each need the user's OK.

## Approaches considered

1. **Reskin only:** new theme tokens, new logo and icons, new strings. Fast and low-risk, but it still looks like the old app in new colors.
2. **Reskin plus identity layer (chosen):** approach 1, plus a leaf motif on banners, a new home brand header, a new splash and intro, a restyled dock, a renamed deceased tab, and garden-themed features. It looks like a different product while keeping v1.32's tested layout.
3. **Full structural rebuild:** new navigation and a new home from scratch. Rejected: it throws away the v1.32 redesign finished hours earlier, and it is far riskier across about 150 screens.

The user handed over the "how" (they chose the name and asked for the result). Approach 2 is my call.

## Identity

**Name.** غَرْس. The tagline is «ازرع اليوم ما تحصده غدًا» ("plant today what you'll harvest tomorrow"), in my own wording, not presented as a hadith. The About page quotes the source hadith with its reference.

**Logo.** A two-leaf sprout rising from the opening of an arch (a mihrab-like curve), built from simple geometric shapes, flat and with no people.

| Use | Look |
|---|---|
| App icon (adaptive) | Olive background, cream sprout, clay seed |
| Monochrome icon | Plain silhouette |
| Web | favicon.png, icon.png, android-icon-*.png, splash-icon.png |
| Flutter | assets/brand/*.png and the mipmap launcher icons |

The SVG sources go in `assets/brand/` (fg.svg, bg.svg, mono.svg). PNGs are rendered from them with `sharp`, which is already in the web project's node_modules.

**Palette.** The theme keeps its current token names (`primary`, `gold`, `goldSoft`, `goldLight`, `goldOnDark`, `*Fill`, `primaryInk`, `goldInk`) so hundreds of call sites don't need renaming. Only the values change.

Light look:

| Token | Value |
|---|---|
| primary (olive) | #4A5D23 |
| primarySoft | #E9EDDC |
| primaryInk | #33421A |
| gold (clay, used as text and accent) | #A84B26 (darkened from #B5532C so clay text passes 4.5:1 on goldSoft) |
| goldInk | #8F3F1F |
| goldSoft | #F6E3D8 |
| goldLight (cream on dark banners) | #F7EBDD |
| goldOnDark (icons and rings on dark banners) | #F0A27E |
| bg (sand) | #F6F1E7 |
| card | #FFFFFF |
| hairline | #E7E0D0 |
| muted | #66695B |

Dark look:

| Token | Value |
|---|---|
| bg | #12140F |
| card | #1B1E16 |
| hairline | #2A2F22 |
| primary | #A8BF7A |
| gold | #E39A72 |
| muted | #A3A89A |
| goldSoft | #3A2A20 |
| primarySoft | #262D1A |

Fixed fills under white text: primaryFill #4A5D23, goldFill #A9532F. sky and rose stay as they are.

Hero gradient `G.primary`: #5A6F2C → #2F3C17. `G.gold`: #CF7A4E → #9E4826. `onPrimaryMuted`: #E6ECD6. The prayer-time sky on home moves from teal to the palette (olive day, clay dusk, olive night) with a darker horizon so the prayer strip passes 4.5:1. The old emerald and gold hexes hard-coded in screens (about 60 uses across both projects) move to the new values or to tokens.

## Redesign layer

- **Banners.** The star pattern behind hero and banner cards is replaced by a soft leaf pattern: small leaf shapes, solid fill at low opacity.
- **Home header.** The brand row shows the logo mark and «غَرْس».
- **Dock.** Olive gradient, with the active tab in cream and clay.
- **Splash and intro.** The native splash shows the new mark on sand (light) or night (dark). The web Intro and the app's first-run text say غَرْس and explain the name in one line with the hadith reference.
- **Deceased tab.** The label «صدقة جارية» becomes «أحبابنا». The screen's content is unchanged, and quoted hadith stay as they are.
- **About.** The new name, the meaning of the name with Bukhari 2320 / Muslim 1553, and the same free-forever and source-credit text.

## New features

1. **«غِراس الجنة»** (`/garden`, screens/garden.dart, app/garden.tsx). A dhikr counter that plants trees in your garden. Its sources, with exact text and grade verified on dorar.net:
   - Tirmidhi 3464 (Albani: sahih): «سبحان الله العظيم وبحمده» plants a palm in Jannah. The app already has this text in sunnah_duas.json.
   - Tirmidhi 3462 (Albani: hasan): Ibrahim's message that the plants of Jannah are سبحان الله والحمد لله ولا إله إلا الله والله أكبر. The app already has this text in learn.json.

   Each tap plants one tree (builder's call: it matches "every word plants a tree" and keeps the counter simple). Trees show in a grid garden, from Material Icons or Ionicons only. It shows today, this week and the total, and the garden grows by rows. Stored on the device under the key `garden` as {date: {dhikrId: count}}. Linked from home, «المزيد» and the search.
2. **«أعمالٌ يجري أجرها»** (`/lasting-deeds`). A guide to the deeds whose reward continues after death:
   - Muslim 1631: صدقة جارية، علم يُنتفع به، ولد صالح يدعو له.
   - Ibn Majah 242 (Albani: hasan): teaching and spreading knowledge, a mushaf left behind, a mosque, a house for travellers, a river, charity given in health.
   - Bukhari 2320 / Muslim 1553: planting.

   Each deed is a card with its evidence and a "how you can do it in the app" link where one fits (share a lesson, the mushaf, سجلّ صدقاتي, الدعاء لأحبابنا). A private checklist ("I've done this") is stored under `lastingDeeds`.
3. **Garden card on home.** A small card with today's trees and a tap through to the garden.

## Version and delivery

- Version 1.33.0+39 (pubspec, about.dart, src/version.ts).
- PARITY.md gets a v1.33.0 section.
- APK file: `apk/ghars-v1.33.0.apk`.
- Commit both repos. Deploy and push only after the user's OK.

## Left to the builder

Exact leaf-pattern geometry, the tree icon per dhikr, card layouts inside the new screens, and the dark-mode splash colors, within the palette above. Run a contrast audit (web, both looks) and an emulator check (both looks) before release.
