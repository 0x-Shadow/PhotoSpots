# PhotoSpot — build plan

## Current status

The current redesign follows the supplied daylight and night references.
It includes a photo-led Home and detail view, compact map previews, blue
selection accents, a lightweight map default and a home-screen light widget.
Panoramas can be marked manually during submission and viewed in the sphere.

See `TODO.md` for the live checklist and `AGENTS.md` for the working rules.

The personal library adds lists, visited stamps, one-time light reminders and
an inbox. Saved covers download for offline viewing. The submit flow includes
a framing guide. Windows visual baselines cover four main screens in both
appearances. Play launch checks are tracked in `docs/PLAY_RELEASE.md`.

## Visual system

- One token set, two palettes: light (cool daylight, white surfaces, blue) and dark
  (ink ground, solid charcoal cards, blue). Tokens live in
  `lib/theme/app_theme.dart`.
- Type is Inter. Titles use weight and size, never tracked capitals.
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
- Visual review is done by rendering the main screens in both modes
  (`build/shots/*.png` during review only; not committed).

## Known constraint

The update check needs a public release channel. Store builds disable it with
`--dart-define=UPDATE_CHECK=false`.
