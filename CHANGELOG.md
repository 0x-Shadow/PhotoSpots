# Changelog

All notable changes to PhotoSpot are documented here. The format is based on
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project
adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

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

[1.0.40]: https://github.com/0x-Shadow/PhotoSpots/releases/tag/v1.0.40
[1.0.39]: https://github.com/0x-Shadow/PhotoSpots/releases/tag/v1.0.39