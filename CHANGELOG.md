# Changelog

All notable changes to PhotoSpot are documented here. The format is based on
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project
adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [1.0.48] - 2026-12-22

### Changed
- New type scale and corner radii. Text uses six roles from
  `AppTypography`; surfaces use the shared card, control and pill radii.
- Home leads with a large photo hero, ink-coloured filter chips and a round
  add button in the bottom bar.
- Saved shows a "Find more spots" card while you have fewer than three saved
  spots. Profile shows up to eight saves in one short strip.
- Route transitions use the platform default slide-up motion. Reduced motion
  turns it off.
- The app uses a single clock source for light forecasts and the sun dial.

### Tests
- Golden screenshots now cover eight main screens in light and dark mode.
- Design tests reject raw font sizes, raw corner radii and extra font
  weights in screens and widgets.

## [1.0.47] - 2026-12-21

### Changed
- Text buttons use the accent colour in both appearances. "View on map" no
  longer looks dim in dark mode.
- Sort chips on Saved and All Spots are 48 pt tall, so they are easier to tap
  and the same size in both appearances.
- Glass pills have a solid control fill, so "Explore map" and the profile
  buttons stay visible in light mode.
- The map fades the labels under the search bar, and the fallback notice names
  the basemap it left.
- Typing in the map search waits 160 ms before it rebuilds the pins.

### Fixed
- The mini map on a spot shows "Try again" when its tiles fail, instead of a
  dead panel.

## [1.0.46] - 2026-12-21

### Changed
- The light theme now uses a light basemap from the same family as the dark
  one. Both modes show the same map shapes, labels and controls, so switching
  appearance changes the colors and not the map.
- The Basemap setting lists Light next to Dark and Street. Match appearance
  picks Light by day and Dark at night.

## [1.0.45] - 2026-12-21

### Added
- A three-page first-use guide, also available from Settings.
- Personal spot lists, visited stamps, light reminders and a home-screen light widget.
- New launcher artwork for Android and iOS.

### Changed
- Redesigned account screens and the navigation dock.
- Split spot uploads into Photos, Location and Details with inline status.
- Refreshed map previews and spot details with a photo-led layout.
- Aligned dark mode with the light layout and glass treatment.
- Kept the add button the same blue in both appearances.
- Added short transitions and press feedback with reduced-motion support.

### Fixed
- Buffered map pin updates after gestures to reduce panning work.
- Improved 360 photo detection, viewing and manual preview selection.

## [1.0.44] - 2026-12-21

### Changed
- Night mode is solid, not glass: cards, the bar, sheets and controls paint
  an opaque charcoal surface with a hairline rim. The blur and the bright
  glass edge are gone, so nothing turns grey over the page.
- The bottom bar has a filled round add action in the middle, between Map and
  Saved. Add is always one tap away; the separate floating add control above
  the bar is gone.
- The hero search field is a white slab in light mode, so its label stays
  readable on the photo.

### Fixed
- Switching between dark and light no longer leaves the old paints behind.
  The app remounts on a mode change, which clears the white text and washed
  cards that made the screen look blank. Widgets built as `const` kept their
  first palette before this.

## [1.0.43] - 2026-12-21

### Fixed
- Light mode: round controls and chips on Categories, Plan trip, New spot,
  Spot detail and the spot form used a white tint made for dark photos, so
  they nearly vanished on warm paper. They now use the mode-aware glass fill
  and read in both modes.

## [1.0.42] - 2026-12-21

### Changed
- Night glass mode: the app now ships the dark reference design, with an
  ink-blue ground, raised charcoal cards, tinted white type and one blue
  signal. Light mode keeps the warm paper palette. Switch under
  Settings > Dark mode; the choice is remembered.
- Home leads with the current best photograph, “Find the light.”, search and
  the spot right now, then today’s light, near spots, golden hour and topics.
- Saved, All Spots and Profile are rebuilt on a shared row and the mockup’s
  simpler layouts. Profile is an avatar, three numbers and a short menu.
- Settings opens on Appearance and groups the rest into Account and App.
- The bottom bar is a four-slot glass capsule with a lit selected tab. The
  raised add disc is gone; add sits in the Home hero and above the bar on
  Profile and non-empty Saved.
- Decorative motion is removed: screens open instantly, lists no longer
  stagger, press feedback has no scale, the tab indicator does not spring.

### Fixed
- 360 photos now look around on drag: surrounding page views no longer take
  the horizontal gesture, the viewer has zoom and reset controls, and
  detection reads the whole file for XMP, not just a window.
- A 2:1 photo without 360 metadata offers “View as 360” in the preview.
- The trending card’s arrow was white on white; it now uses the action pair.
- Labels no longer use tracked capitals.


## [1.0.41] - 2026-12-20

### Changed
- A new visual system: warm paper ground, white glass cards and a terracotta
  accent. The dark grey glass is gone, and every screen follows the same
  palette.
- Home is a light-first page: today’s light and weather at the top, then the
  spot of the day, the golden-hour rail and topics. The full-bleed hero photo
  and the community banner are gone.
- Settings is a short hub. Account, Feed, Map & display, Data & storage and
  About each have their own page, so no screen holds every setting at once.
- The bottom bar keeps the glass capsule but now reads as white glass, with a
  terracotta selected slot.

### Added
- A light engine: the app computes the current phase (night, blue hour, golden
  hour, daylight), the next change, the time left and the sun’s path for any
  spot, with no network.
- Weather for the current position from Open-Meteo, keyless, to show whether
  tonight’s sky will show the light. Failures show nothing.
- Spot of the day, chosen once per day from the ranked spots.
- Search by light: limit results to spots in golden hour, blue hour, daylight
  or night right now.
- Share a walk: the trip planner now sends an ordered stop list with one map
  link per stop.
- Error log: the last 20 errors stay on the device and can be copied from
  Settings for a support mail. No crash service, no account.
- Offline feed: the last successful list of spots is kept on the device, so
  Home, search and the map open without a connection instead of an error page.
  Map tiles and photos still need the network.

### Fixed
- 360° photos now open in a real spherical viewer: drag in every direction,
  pinch to zoom, double-tap to recentre. The old viewer only panned a flat
  strip.
- 360° detection reads XMP from the start and the end of the file, accepts
  Insta360 and GoPro tags, and checks PNG as well as JPEG. Drone panoramas are
  no longer missed — and are uploaded at up to 4096 px wide instead of 1600,
  so they stay sharp inside the viewer.
- Version metadata updated to 1.0.41 (version code 41).

## [1.0.40] - 2026-12-20

### Added
- Public privacy, terms and account-deletion pages on the project site, used
  by the app and as the Play Console URLs.
- `store/` with the 512 px icon, a 1024 × 500 feature graphic, listing copy and
  the data-safety answers.
- `ACCOUNT_DELETION_URL` and a "Delete account on the web" row in Settings, so
  people can remove an account without reinstalling the app.
- Release pages now carry install steps and the APK's SHA-256, plus a
  `photospot-<version>.apk.sha256` asset next to the package.
- The website reads the latest release and shows its size, date, checksum and
  notes, instead of a hard-coded version.

### Changed
- `UPDATE_CHECK=false` hides the update section for store builds. Play builds
  must not point at a GitHub download.
- Camera and location are declared as optional features, so tablets and
  Wi-Fi-only phones can still install the app.

### Fixed
- Version metadata updated to 1.0.40 (version code 40).

## [1.0.39] - 2026-12-05

### Changed
- Rebuilt the glass material as a dark translucent slab with a directional
  rim and soft two-layer shadow instead of a white wash.
- Collapsed the publish composer from two steps into a single scrolling page
  (photos, location, details) with publishing pinned to the bottom.
- Restyled the marketing site with an Apple-style product page: centred
  keynote hero, full-width translucent nav bar, segmented app-screen control,
  rounded cards, closing section on black.
- Version bumped to 1.0.39.

### Fixed
- `PGRST204` when publishing photos whose schema has no `is360` column
  (retry without the column; see `supabase_fix_photos_is360.sql`).
- Photo location detection: EXIF first, then a native MediaStore lat/lng
  fallback, then the device fix.
- Map lag: removed per-tile fade animations, trimmed tile buffers, capped
  markers, stopped the spot card from re-blurring the live map, and isolated
  the pulsing location dot.

### Added
- `--dart-define=PERF_OVERLAY=true` for on-device frame profiling.
- Native `readOriginalPhoto` channel returning bytes + lat/lng.

## [1.0.38] - 2026-12-04
## [1.0.37] - 2026-12-04
## [1.0.36] - 2026-12-04

### Changed
- Glass chrome carried onto sheets, dialogs, and snackbars.
- Map controls routed through the shared glass material.
- Spot detail sticky bar frosted.

[1.0.42]: https://github.com/0x-Shadow/PhotoSpots/releases/tag/v1.0.42
[1.0.41]: https://github.com/0x-Shadow/PhotoSpots/releases/tag/v1.0.41
[1.0.40]: https://github.com/0x-Shadow/PhotoSpots/releases/tag/v1.0.40
[1.0.39]: https://github.com/0x-Shadow/PhotoSpots/releases/tag/v1.0.39
