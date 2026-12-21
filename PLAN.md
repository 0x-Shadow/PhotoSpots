# PhotoSpot — build plan

## Current status

v1.0.41 shipped the warm-paper redesign. The current work (1.0.42) rebuilds
the surface against the supplied mockup: a night-glass mode that matches the
mockup, a light mode that keeps the paper system, a simpler profile, a list
based Saved page, a settings hub with Appearance first, and a 360 viewer that
takes over horizontal drags.

See `TODO.md` for the live checklist and `AGENTS.md` for the working rules.

## Visual system

- One token set, two palettes: light (paper, white glass, terracotta) and dark
  (ink ground, solid charcoal cards, blue). Tokens live in
  `lib/theme/app_theme.dart`.
- Type is Inter. Titles use weight and size, never tracked capitals.
- Cards are a single raised surface with a hairline rim. Dark mode removes
  drop shadows and lifts cards by lightness instead.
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
- Home: light card, near list, golden-hour rail, topics.
- Map: pins, clusters, filters, sorting, location, floating card, save.
- Spot detail: gallery (360 aware), facts, light dial, comments, share,
  directions, save, author, report, edit.
- Saved: sort, remove, local persistence.
- Publish: three steps, EXIF location, 360 detection, review, compressed upload.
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
