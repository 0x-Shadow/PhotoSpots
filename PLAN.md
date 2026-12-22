# PhotoSpot — build plan

## Current status

The current redesign follows the supplied daylight and night references.
It includes a photo-led Home and detail view, compact map previews, blue
selection accents, a lightweight map default and a home-screen light widget.
Panoramas can be marked manually during submission and viewed in the sphere.

See `TODO.md` for the live checklist and `AGENTS.md` for the working rules.

The personal library adds lists, visited stamps, one-time light reminders and
an inbox. Saved covers download for offline viewing. The submit flow includes
a framing guide. Play launch checks are tracked in `docs/PLAY_RELEASE.md`.

Editorial atlas Phase 1 is complete: the six-role type scale and three radius
tokens are enforced across every screen, motion runs on one system, Home uses
a 42% photo hero with ink chips and a circular add action, Saved invites one
more discovery when it holds one or two places, and the Profile saves strip is
capped at eight 64 px thumbnails. Widget goldens now cover eight screens in
both appearances (16 images in `test/goldens/`). Phase 2 — warm paper/ink
palette and a serif display face — waits for its own plan after these goldens
are reviewed (`docs/superpowers/specs/2026-12-22-editorial-atlas-design.md`).

## Visual system

- One token set, two palettes: light (cool daylight, white surfaces, blue) and dark
  (ink ground, solid charcoal cards, blue). Tokens live in
  `lib/theme/app_theme.dart`.
- Type is Inter in six roles (`AppTypography`): display 40, headline 28,
  title 17, body 15, caption 12.5, label 13. Weights are 400, 600 and 700.
  Titles use weight and size, never tracked capitals.
- Radii come from `AppRadius`: card 20, control 14, pill full. Raw font sizes,
  radii and extra weights are banned by the design-system scan test.
- Cards share their shape, hairline rim and shadow geometry in both modes.
  Palette values provide the appearance-specific contrast.
- The glass material (`lib/widgets/glass.dart`) is the only frosted surface.
  It is used for the bottom bar, search fields and controls over photos.

## Layout targets (mockup)

| Screen | Shape |
| --- | --- |
| Home | Photo hero, "Find the light.", search pill, current best spot, then Today's light, Near you, Golden hour, Topics |
| Map | Full-bleed tiles, search pill and filter row on top, round controls right, spot card above the bar |
| Spot detail | Photo gallery with back/save circles, title and facts below, action bar |
| Saved | Big title, sort chips, one row per spot, empty state with + and Explore map |
| Profile | Gear, avatar, name, Edit profile, three stats, short menu, log out |
| All Spots | Title, sort chips, rows |
| Settings | Appearance switches first, then Account and App groups, log out |

## Functional surface

- Splash on first launch, then the shell (bar on phones, rail on wide screens).
- Home: photo hero, light card, near list, golden-hour rail, topics.
- Home-screen widget: next golden-hour window, backed by an app snapshot.
- Map: pins, clusters, filters, sorting, location, floating card, save.
- Spot detail: gallery (360 aware), facts, light dial, comments, share,
  directions, save, author, report, edit.
- Saved: sort, remove, local persistence.
- Publish: Photos, Location and Details steps, EXIF location, 360 detection, compressed upload.
- Profile and settings: account, feed, map, data, updates, legal, appearance.
- Updates: GitHub release check with snooze; tag-driven release workflow.

## Data

`SpotRepository` with `MockSpotRepository` (demo spots) and
`SupabaseSpotRepository` (email auth, Postgres, Storage). Saved IDs persist
locally and sync when a session exists.

## Verification

- `flutter analyze` clean.
- `flutter test` covers ranking, persistence, token contrast, navigation
  geometry, 360 detection, submit bytes and responsive flows.
- Visual review is done with 16 committed widget goldens (Home, Saved,
  Profile, Settings, Spot Detail, Search, Submit and Map in both modes,
  `test/goldens/`); run them with `PHOTOSPOT_GOLDENS=1` and
  `--dart-define=APP_VERSION=1.0.0`. Map tiles need network, so the Map golden
  records the canvas, pin and chrome with the tile-unavailable notice.

## Known constraint

The update check needs a public release channel. Store builds disable it with
`--dart-define=UPDATE_CHECK=false`.
