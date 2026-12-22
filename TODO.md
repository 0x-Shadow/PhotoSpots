# PhotoSpot checklist

Last updated: 2026-12-22. Update this file when an item changes state.

## Editorial atlas — Phase 1 (done)

- [x] Six-role type scale (`AppTypography`: display 40, headline 28, title 17,
      body 15, caption 12.5, label 13) and three radii (`AppRadius`: card 20,
      control 14, pill full)
- [x] Scan test bans raw `fontSize`, `BorderRadius.circular(<number>)` and
      `w500`/`w800`/`w900` in `lib/screens` and `lib/widgets`
- [x] All screens and widgets migrated to the type roles and radius tokens
- [x] One motion system: instant page-transition builder removed, Material
      routes use platform defaults, `AppMotion.slideUp` + reduced-motion guard
- [x] Home hero at 42% of the viewport, glass spot chip, ink selected chips,
      circular add action in the dock, monochrome topic chips
- [x] Saved shows a quiet "Find more spots" card for one or two saves (never in
      the empty state); Profile saves strip is capped at eight 64 px thumbnails
      with 44 pt targets and semantics labels
- [x] Goldens cover eight screens in both modes (16 images): Home, Saved,
      Profile, Settings, Spot Detail, Search, Submit and Map
- [x] Light countdown, sun dial and Settings switch are deterministic in
      goldens (injectable clock, settled animations, appearance-synced state)
- [x] Map golden records canvas, pin and chrome with the tile-unavailable
      notice; street tiles need network and are not captured in tests
- [ ] Editorial atlas Phase 2 (warm paper/ink palette, serif display face)
      after reviewing the Phase 1 goldens — spec gate before code

## Now — design rebuild

- [x] Two-mode token system (light paper / dark glass) in `app_theme.dart`
- [x] Dark mode switch persisted in `SettingsState.themeMode`
- [x] Add short accessible route, selection, press and upload-step transitions without list staggering
- [x] Home rebuilt around a photo hero with "Find the light." and search
- [x] Saved rebuilt as a list with a mockup-style empty state
- [x] Profile rebuilt: avatar, stats, short menu, log out
- [x] Settings hub rebuilt with Appearance first
- [x] All Spots rebuilt on the shared `SpotRow`
- [x] Bottom bar rebuilt: four destinations, lit selected tab, filled add
      action in the middle
- [x] Light and dark share component layouts, glass layers and elevation
- [x] Mode switch remounts the app, so no widget keeps the old palette (the
      white-on-white screen is gone)
- [x] Persistent add control above the bar (all tabs except Map)
- [x] 360 detection widened; manual "View as 360" in preview; page views no
      longer steal 360 drags; zoom/reset controls in the viewer
- [x] Spot detail rebuilt to the reference: title over the photo, description,
      View on map pill, save in the hero, more menu in the action bar
- [x] Map pins, menu glyphs, nav selection and list rows matched to the
      reference

## Design decisions

- Home uses a location shortcut and the central publish action.
- Map keeps filters and sorting in a sheet, with search and locate on top.
- Spot detail keeps the gallery, light card, comments and engagement below
  the photo. Profile and Settings retain the app's additional tools.

## Verify before release

- [x] Render Home, Saved, Profile and Settings in both modes and review the
      images (widget goldens, not a device)
- [x] Render Spot Detail, Search, Submit and Map in both modes and review the
      images (now eight screens × two modes in `test/goldens/`)
- [ ] View Home, Map, Spot detail, Saved, Profile, Settings on a real device
      in both modes
- [ ] Check the 360 viewer with a real DJI/Insta360 file
- [ ] Confirm map chrome (search, filters, spot card) reads in light mode
      and on a phone (the light canvas tile URLs were checked; the map was not
      viewed on a device)
- [x] Second pass on Submit, Auth, Search, Categories, Plan trip, Legal for
      new tokens and copy (light-mode glass fills fixed)

## Next features (research-backed, from the earlier list)

- [x] Home-screen light widget for Android and iOS, with app snapshot
- [x] Automatically download saved covers for offline viewing
- [x] One-time golden-hour alerts with device notifications
- [x] Visited stamps on spots
- [x] Personal lists stored on the device
- [x] Notifications centre for due light reminders
- [x] Camera framing guide with a rule-of-thirds example
- [x] Windows visual baselines for Home, Saved, Profile and Settings in both modes

- [x] Pin my location in the submission map
- [x] Show the cover date recorded by the backend when available

## Blocked on owner (Supabase SQL)

- [ ] Moderator tools
- [ ] Duplicate merge
- [ ] Rate limits
- [ ] Private counters

## Play release

- [x] Document launch checks in `docs/PLAY_RELEASE.md`
- [ ] Resolve broad photo access before Play submission
- [ ] Verify production backend, account deletion and community moderation
- [ ] Verify device performance, notifications, offline saves and widgets
- [ ] Complete Play Console listing, declarations and applicable testing
- [ ] Upload a production Android App Bundle after owner review

## Done in 1.0.41

- Warm paper redesign, real 360 viewer, settings split, offline feed cache.

## Redesign follow-up

- [x] Cool daylight palette and blue selection accents
- [x] Photo-led Home and detail, compact map preview
- [x] Static location marker and lightweight map pins by default
- [x] Manual panorama selection during upload and preview switching
- [ ] Verify map frame times and real stitched DJI and GoPro exports on devices
- [ ] Verify widget signing and refresh on Android and iOS devices

## Navigation and map polish

- [x] Integrate the add action into the navigation dock
- [x] Split upload into photo, location and detail steps
- [x] Refresh buffered map pins after gestures settle
- [x] Redesign the map preview and spot detail hierarchy
- [x] Redesign account entry for light and dark appearances
- [x] Add a three-page first-use guide, available again in Settings
- [x] Replace Android, iOS and store launcher artwork
- [ ] Verify map frame times and upload flows on physical Android and iOS devices
