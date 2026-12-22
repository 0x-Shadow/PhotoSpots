# PhotoSpot — working notes for every agent

This file is the shared contract. Read it before you change code. Keep it
current: if you change a rule or finish a roadmap item, update this file, the
plan in `PLAN.md` and the checklist in `TODO.md` in the same change.

## What this app is

PhotoSpot (package `photospot`) is a Flutter app: a community map of photo
spots, with light forecasts, saves, trip plans, reviews and photo upload
(including spherical 360 images). Backend is Supabase when `--dart-define`
values are present; otherwise the app runs in demo mode with mock data.

- Repo: `0x-Shadow/PhotoSpots`
- Site: https://0x-shadow.github.io/PhotoSpots/
- Platforms: Android + iOS. The web platform is not configured.

## Commands

```bash
C:/Users/nikol/flutter/bin/flutter analyze
C:/Users/nikol/flutter/bin/flutter test
C:/Users/nikol/flutter/bin/flutter build apk --release   # release is CI-driven
```

- CI runs analyze, tests and a release build on every push to `main`.
- `tool/release_notes.py` and `tool/make_store_assets.py` build release copy
  and store art. Release workflow ignores `site/**`, `docs/**` and `*.md`.
- `tool/strip_palette_const.py` removes `const` from expressions that read
  `AppColors.*` / `AppShadows.*`. Run it after adding a `const` widget that
  uses those tokens, then run analyze.

## The design system (read `docs/DESIGN.md` first)

Two modes, one system:

- Light: cool daylight `#F4F6FB`, white surfaces, blue `#2865E3`.
- Dark: ink-blue ground `#0B0F17`, blue `#4C8DFF`.
  Both modes share the light layout, component structure and glass treatment.
  Only palette values and system brightness change.
- Map overlays and the bottom bar use flat material to avoid sampling the moving map.
- The bottom bar has four destinations plus a filled round add action in the
  middle. It opens the submit sheet and never takes a selected state.
- A mode switch remounts `MaterialApp` (keyed by appearance). `const` widgets
  keep their first paint otherwise, which left light text on the new ground.

Rules that bind every screen:

1. Colours come from `AppColors` (static getters over `AppPalette`). Never
   hard-code a colour for text, ground or border. Photo overlays may use
   white/black scrims because they sit on a photograph.
2. No tracked-capital labels, no eyebrow above a heading. Sentence case.
3. Use short transitions for routes, selection, upload steps and presses.
   Respect reduced motion. Keep lists and map gestures free of decorative
   animations and avoid continuous decorative motion.
4. Cards are surfaces, not frames: one card layer, a hairline rim, no nested
   cards.
5. Every tap target is at least 44 pt; every interactive control has a
   semantics label.
6. Body text clears WCAG AA in both modes.
7. Copy is plain and short. No middle-dot meta strings, no emoji as icons.
8. Type and radii come from tokens: use `AppTypography` roles (`display`,
   `headline`, `title`, `body`, `caption`, `label`) and `AppRadius`
   (`card`, `control`, `pill`). Never write a raw `fontSize`,
   `BorderRadius.circular(<number>)` or `w500`/`w800`/`w900` in screens or
   widgets; the scan in `test/design_system_test.dart` fails the build.

The reference mockup lives in the conversation and is the layout target for
Home, Map, Spot detail, Saved, Profile, All Spots, Empty Saved and Settings.

## Where things live

| Area | Files |
| --- | --- |
| Tokens, themes, layout metrics | `lib/theme/app_theme.dart` |
| Type roles (`AppTypography`) | `lib/theme/app_typography.dart` |
| Route and motion helpers | `lib/theme/app_animations.dart` |
| Shared UI kit | `lib/widgets/ui_kit.dart` |
| Row used by every list | `lib/widgets/spot_row.dart` |
| Glass material | `lib/widgets/glass.dart` |
| Shell + bottom bar | `lib/screens/root_shell.dart` |
| Screens | `lib/screens/` |
| State | `lib/state/` (`SettingsState.themeMode` is persisted) |
| 360 detection | `lib/services/photo_format.dart` |
| 360 viewer | `lib/widgets/photo_360_viewer.dart` |
| Tests | `test/` (harness in `test/helpers/test_harness.dart`) |
| Account entry and first-use guide | `lib/screens/auth_screen.dart`, `lib/screens/onboarding_screen.dart` |
| Launcher artwork | `tool/make_launcher_icons.py` |
| Personal lists, stamps and reminders | `lib/state/spot_library.dart` |
| Offline covers | `lib/services/offline_photos.dart` |

## 360 photos

- Detection: XMP (`equirectangular`, `ProjectionType=spherical`,
  `UsePanoramaViewer`) plus a 2:1 shape at 3000 px or wider.
- `PhotoFormat.looksEquirectangular` (2000 px+) is the softer check used to
  offer a manual "View as 360" switch in the photo preview.
- The viewer is a warped spherical mesh. It needs horizontal drags, so any
  surrounding `PageView` must set `NeverScrollableScrollPhysics` while the
  current photo is 360.
- Uploads keep up to 4096 px for 360 and strip metadata from the file.
- The submit form allows marking each cover photo as a stitched panorama.
  Raw camera projects and video must first be exported as equirectangular images.

## Theme switching

`main.dart` watches `SettingsState`, calls `AppColors.use(appearance)` and
rebuilds `MaterialApp` with a keyed `AppEntry`. Toggling is instant from
Settings > Dark mode. Any new screen must read tokens in `build`, not cache
them in fields, or it will keep the old mode.

## Known limits

- Features 14, 19 and 21–24 in the old brainstorm need Supabase SQL the owner
  must run (`supabase_setup.sql`, `supabase_fix_photos_is360.sql`).
- Visual checks are done by rendering widget screenshots (16 goldens cover
  Home, Saved, Profile, Settings, Spot Detail, Search, Submit and Map in both
  modes); CI compares them on Linux in UTC, so regenerate goldens on Linux with
  `TZ=UTC`. There is no configured web build and no emulator in CI.
- Map tiles need network, so the Map golden shows the canvas, pin and chrome
  with the tile-unavailable notice instead of street tiles.

## Home-screen light widget

Android uses an app widget and iOS uses a WidgetKit extension. The app supplies
up to three days of golden-hour windows for the first saved spot, or the first
recommended spot when none are saved. Open the app to refresh the snapshot.
iOS signing requires the shared app group `group.com.photospot.photospot` on
both targets.
