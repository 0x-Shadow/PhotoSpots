# Changelog

All notable changes to PhotoSpot are documented here. The format is based on
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project
adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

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

[1.0.39]: https://github.com/0x-Shadow/PhotoSpots/releases/tag/v1.0.39
EOF