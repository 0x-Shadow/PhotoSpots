# PhotoSpot checklist

Last updated: 2026-12-21. Update this file when an item changes state.

## Now — design rebuild

- [x] Two-mode token system (light paper / dark glass) in `app_theme.dart`
- [x] Dark mode switch persisted in `SettingsState.themeMode`
- [x] Remove decorative motion: instant routes, no stagger, no press scale
- [x] Home rebuilt around a photo hero with "Find the light." and search
- [x] Saved rebuilt as a list with a mockup-style empty state
- [x] Profile rebuilt: avatar, stats, short menu, log out
- [x] Settings hub rebuilt with Appearance first
- [x] All Spots rebuilt on the shared `SpotRow`
- [x] Bottom bar rebuilt: four destinations, lit selected tab, filled add
      action in the middle
- [x] Night mode uses solid surfaces; the badge, cards and bar no longer blur
      or show a glass edge
- [x] Mode switch remounts the app, so no widget keeps the old palette (the
      white-on-white screen is gone)
- [x] Persistent add control above the bar (all tabs except Map)
- [x] 360 detection widened; manual "View as 360" in preview; page views no
      longer steal 360 drags; zoom/reset controls in the viewer
- [x] Spot detail rebuilt to the reference: title over the photo, description,
      View on map pill, save in the hero, more menu in the action bar
- [x] Map pins, menu glyphs, nav selection and list rows matched to the
      reference

## Still not exactly like the reference

- [ ] Home: the reference has a single paper-plane control top right; we keep
      add there because the game needs a publish entry point.
- [ ] Map: the reference has no category filter row and its top-right control
      is locate; we keep filters and sorting so the map stays usable.
- [ ] Spot detail: gallery strip, light card, comments and engagement counts
      sit below the reference layout; they are kept features, not mockup items.
- [ ] Profile: guests have no Log out row, and Plan a trip is an extra row.
- [ ] Settings: Feed and Data & storage are extra pages under the same style.

## Verify before release

- [x] Render Home, Saved, Profile and Settings in both modes and review the
      images (widget goldens, not a device)
- [ ] View Home, Map, Spot detail, Saved, Profile, Settings on a real device
      in both modes
- [ ] Check the 360 viewer with a real DJI/Insta360 file
- [ ] Confirm map chrome (search, filters, spot card) reads in light mode
- [x] Second pass on Submit, Auth, Search, Categories, Plan trip, Legal for
      new tokens and copy (light-mode glass fills fixed)

## Next features (research-backed, from the earlier list)

- [ ] Home-screen light widget
- [ ] Auto offline download for saved spots
- [ ] Golden-hour alert
- [ ] Visited stamps on spots
- [ ] User lists (beyond a single Saved set)
- [ ] Notifications centre
- [ ] Camera framing guide
- [ ] Golden tests for the main screens

## Blocked on owner (Supabase SQL)

- [ ] Stand-here pin
- [ ] Freshness of photos
- [ ] Moderator tools
- [ ] Duplicate merge
- [ ] Rate limits
- [ ] Private counters

## Done in 1.0.41

- Warm paper redesign, real 360 viewer, settings split, offline feed cache.
