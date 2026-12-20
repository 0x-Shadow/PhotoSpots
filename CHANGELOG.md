# Changelog

All notable changes to PhotoSpot are documented here. The format is based on
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project
adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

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

[1.0.41]: https://github.com/0x-Shadow/PhotoSpots/releases/tag/v1.0.41
[1.0.40]: https://github.com/0x-Shadow/PhotoSpots/releases/tag/v1.0.40
[1.0.39]: https://github.com/0x-Shadow/PhotoSpots/releases/tag/v1.0.39