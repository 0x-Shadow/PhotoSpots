# PhotoSpot editorial overhaul — design spec

Status: awaiting owner review. Date: 2026-12-22. Direction: **A, phased**
(chosen over B cinematic night-first and C minimal cleanup).

## 1. Problem (evidence, 2026-12-22)

Rendered evidence: `test/goldens/{light,dark}-{home,saved,profile,settings}.png`
(390px). Map and spot detail have no goldens; findings about them are
code-based and marked PLAUSIBLE.

- **System not enforced.** Source audit: 23 distinct `fontSize:` values
  (`12`×32, `12.5`×29, `13`, `13.5`, `14.5`, `15.5`, `11.5`, …) and 15 distinct
  `BorderRadius.circular` values (`999, 16, 14, 12, 22, 18, 20, 10, 9, 6, 26…`)
  despite `AppRadius` defining 5 values (`lib/theme/app_theme.dart:457`).
  Screens hand-write `TextStyle`s and bypass `AppTypography`
  (`lib/widgets/spot_row.dart:68`, `lib/widgets/light_card.dart:166`).
  Weights in use run 400–800 (5 values) against a 3-weight rule.
- **Home buries the product.** `_Hero` is `clamp(520, 900)` tall
  (`lib/screens/home_screen.dart:170`); today's-light card, Near you and
  Golden hour all start below the fold. The best spot renders twice (hero
  photo + `_SpotStrip` thumbnail). In light mode the hero gradient is 95%
  background colour at the top, so the photo hero reads as a flat grey header.
- **Headline breaks badly.** Locked to a 220px box at 46pt
  (`home_screen.dart:220`), it wraps "Find the / light." — the first thing seen.
- **Two primaries compete.** The Saved "Recent" chip is a solid-blue flood and
  the nav add action is a blue squircle (46×46, radius 16) inside a radius-26
  capsule (`lib/screens/root_shell.dart:220,253`). Selected nav state fires
  three signals at once (soft pill + accent icon + bold label). This violates
  DESIGN.md's "one accent posture per screen."
- **Cards nearly invisible.** Light: white on `#F4F6FB`, hairline `#E4E9F1`.
  Dark: `#151B26` on `#0B0F17`; shadow separation does not read in dark.
- **Motion contradicts itself.** `AppPageTransitionsBuilder` returns `child`
  unchanged (`app_theme.dart:579`, "screens appear immediately") while
  `AppMotion.slideUp` animates 220ms and `PressButton` scales to 0.97 with
  haptics (`lib/theme/app_animations.dart:40,166`). Route feel depends on
  route type.
- **Topic colours break the accent rule.** Six category hues used as icon
  tints on Home (`catDate`, `catFriends`, … in `app_theme.dart:113`).
- **Thin states.** Saved with one item is ~60% empty ground in both modes
  with no next action. Profile "Your saves" is one thumbnail cropped at the
  fold. Only 4 of ~17 screens have goldens.

Strengths to keep: palette-token architecture (restyle = token swap),
AA contrast asserted by `test/design_system_test.dart`, 44pt+ targets with
semantics labels, the solar/light engine, demo/Supabase repository split.
`flutter analyze` is clean today; this overhaul is visual, not functional.

## 2. Goals

1. One enforced type scale and radius scale — no raw sizes in screens.
2. Home shows hero, search, best spot, today's light and Near you within
   roughly the first screen and a half.
3. A nameable identity: photographer's field guide ("editorial atlas") —
   warm paper/ink, serif display type, one sunset-derived accent.
4. Exactly one motion system.
5. Every main screen golden-covered in both modes after the change.

## 3. Non-goals

- No data, backend, Supabase schema, or feature changes.
- No tab order, screen inventory, or data-flow changes.
- No new dependencies except one bundled display font (Phase 2).
- Inter stays the UI/body face; only display/headline roles change.
- Map tile sources unchanged (Esri Light/Dark Gray canvas family).

## 4. Phase 1 — enforcement and hierarchy (no new assets, ships alone)

Palette, fonts and accent unchanged from today (`#F4F6FB` / `#0B0F17`,
accent `#2865E3` / `#4C8DFF`).

### 4.1 Type roles (the only sizes after this phase)

| Role | Size / height | Weight | Replaces |
| --- | --- | --- | --- |
| display | 40 / 1.05, tracking −1.2 | 700 | 42, 46 |
| screenTitle | 28 / 1.15, tracking −0.8 | 700 | 30, 32, 26, 24 |
| section | 17 / 1.3 | 600 | 16, 18, 19, 20(section use) |
| body | 15 / 1.5 | 400 | 14, 15.5 |
| caption | 12.5 / 1.4 | 400 | 12, 11.5, 11 |
| label | 13 / 1.3 | 600 | 13.5, 14.5 |

Rules: weights only 400/600/700. `20` and `13.5` in `_TimeCell`
(`light_card.dart:268`) map to label/body value roles. All screens read
styles via `AppTypography` roles; hand-written `TextStyle(fontSize: …)` in
`lib/screens/` and `lib/widgets/` is deleted outside `app_theme.dart` and
`app_typography.dart`. Hero metric numbers (e.g. light-card countdown) use
`section` at 700, not a bespoke 20/800.

### 4.2 Radii (the only radii after this phase)

- `card` 20 — cards, sheets, rows, dialogs, thumbnails ≥ 56px.
- `control` 14 — thumbnails < 56px, inputs, small controls, nav selected pill.
- `pill` 999 — chips, search, capsule ends (capsule radius = height/2).

Delete 26/22/18/12/10/9/6 usages: nav capsule `root_shell.dart:220` → pill,
add action `:261` → pill (circle), `SpotRow` thumb `spot_row.dart:47` stays
14 (becomes `control`), dialog/sheet radii in `AppTheme` → card.

### 4.3 Hero and Home order

- Hero height: `0.42 × screen height`, clamped 320–420 (`home_screen.dart:170`).
- Scrim: black gradient only (0.32 bottom → transparent at 60%, 0.18 top),
  in both modes — never background-colour wash. Headline/sub copy in white
  (`onAction`-equivalent photo tokens are permitted; copy sits on photo).
- Headline: display role, width unconstrained up to 300, "Find the light."
  on one line at 390px width.
- `_SpotStrip` becomes an overlay chip on the hero's bottom edge
  (glass over photo: title + distance, no duplicate white card). Search pill
  sits directly under it, still overlaid on the photo.
- Order below hero unchanged: TodayLightCard, Near you, Golden hour, Topics.
  Goal: light card's top edge visible without scrolling at 390×844.

### 4.4 Nav and chips — one signal

- Selected sort/filter chip: neutral ink fill (`action` token) + `onAction`
  text. Unselected: `surface` + hairline. Accent no longer fills chips.
- Nav selected state: icon + label in accent, no soft-pill background
  (one signal, not three). Add action: true circle (46px, pill radius),
  accent fill — the single accent surface in the bar.
- Topic icons on Home: monochrome `textSecondary`; per-category colours
  remain defined but unused for icon tint (kept for map pins/categories
  screens only, pending Phase 2 review).

### 4.5 Motion — one system

Delete `AppPageTransitionsBuilder` from `AppTheme.pageTransitionsTheme`
(all platforms). `AppMotion.slideUp` / `slideUpModal` + `PressButton` scale
0.97 + haptics become the only system. Durations unchanged
(instant 120ms, quick 220ms, layout 340ms), reduced-motion respected via
existing `durationOf`. `RevealItem` no-op kept (already reduced to `child`).

### 4.6 Empty/thin states

- Saved with < 3 items: after the list, a quiet card "Find more spots" →
  Map tab. (Does not appear when empty — existing empty state stays.)
- Profile "Your saves": horizontal strip of up to 8 thumbnails (44px+
  targets) instead of a single cropped image.

## 5. Phase 2 — identity (token swap + one font)

Only after Phase 1 lands and goldens are green. Because Phase 1 makes every
screen token- and role-driven, Phase 2 touches `app_theme.dart`,
`app_typography.dart`, `pubspec.yaml` and goldens — not screen layouts.

### 5.1 Palette (warm editorial; all pairs must pass AA in tests)

Light — "paper":

- background `#F7F3EC`, surface `#FFFEFA`, surfaceElevated `#FFFBF3`
- hairline: ink `#1C1917` at 10%
- textPrimary `#1C1917`, textSecondary `#57534E`, textFaint `#6B6560`
  (verify ≥4.5:1 on background; adjust faint, not the test)
- action `#292524` (warm near-black), onAction `#FFFBF3`
- accent `#9A3412` (burnt orange, text-safe on paper),
  accentSoft `#9A3412` at 12%
- star `#B45309`, danger `#B91C1C`, success `#15803D`, like `#BE185D`

Dark — "ink":

- background `#141110`, surface `#1F1B18`, surfaceElevated `#2A2420`
- hairline: white at 12%
- textPrimary `#F5EFE6`, textSecondary `#A8A29E`, textFaint `#9C948C`
  (verify ≥4.5:1 on background)
- action `#E7E5E4`, onAction `#1C1917`
- accent `#FB923C`, accentSoft at 15%
- star `#F59E0B`, danger `#F87171`, success `#4ADE80`, like `#F472B6`

Glass tokens re-derive from the warm grounds following the existing pattern
(glassScrim/control/border per mode). Map chrome uses flat surface fills as
today; Esri gray canvas stays neutral against warm chrome (accepted).

### 5.2 Display font

Add **Fraunces** (SIL OFL 1.1; include licence text in assets) for
`display` and `screenTitle` roles only, weights 600/700, bundled as
`assets/fonts/Fraunces.ttf` (+ licence file). Body/label/caption stay Inter.
If the font file cannot be obtained with licence intact, Phase 2 falls back
to Inter bold for display and ships palette-only — decision recorded in the
Phase 2 plan, not silently substituted.

### 5.3 Full-bleed photo rows (evaluate in goldens, adopt or revert)

`SpotRow` variant for Home Near you: photo fills the row's left 96px
edge-to-edge (no inset card padding), text right, divider hairline between
rows. Adopt only if light+dark goldens read better than the card row;
otherwise Phase 1 card row stays. This is the one Phase 2 layout experiment
and is explicitly reversible.

## 6. Files touched

Phase 1: `lib/theme/app_theme.dart`, `lib/theme/app_typography.dart`,
`lib/theme/app_animations.dart` (builder deletion only), `lib/screens/
home_screen.dart`, `lib/screens/root_shell.dart`, `lib/screens/saved_screen.dart`,
`lib/screens/profile_screen.dart`, `lib/widgets/spot_row.dart`,
`lib/widgets/light_card.dart`, `lib/widgets/ui_kit.dart`,
`lib/widgets/place_card.dart`, `lib/widgets/glass.dart`,
`lib/widgets/settings_tiles.dart`, plus mechanical `TextStyle`/radius
sweeps in remaining screens (map, detail, search, submit, auth, settings).
Tests: `test/design_system_test.dart` (add raw-size ban), goldens refreshed.

Phase 2: `lib/theme/app_theme.dart`, `lib/theme/app_typography.dart`,
`pubspec.yaml`, font assets, possibly `lib/widgets/spot_row.dart`;
`AGENTS.md`/`docs/DESIGN.md` token tables updated in the same change
(AGENTS.md contract: update plan + checklist with rule changes).

## 7. Verification (per phase, both modes)

1. `flutter analyze` clean; `flutter test` green.
2. New/updated widget goldens **looked at**, not just regenerated:
   Home, Map, Spot detail, Saved, Profile, Settings, Search, Submit —
   light and dark, 390px. Map/Detail goldens are new in Phase 1
   (closes the "never visually reviewed" gap).
3. `design_system_test.dart` gains: banned-raw-size scan over
   `lib/screens` + `lib/widgets` (fontSize and BorderRadius.circular),
   AA pairs for every new Phase 2 token pair.
4. Manual checks from TODO.md unchanged: real-device pass still pending
   and remains tracked separately (not claimed by this spec).

## 8. Risks

- **Golden churn:** every golden changes; review diffs screen-by-screen,
  do not blanket-accept.
- **Font bundling:** Fraunces variable/static TTF size and OFL compliance;
  fallback is palette-only (5.2).
- **Warm chrome vs grey map:** accepted for Phase 2; revisit only if
  goldens show a clash.
- **Scope creep:** raw-size sweep is mechanical but touches many files;
  do it as its own commit per phase, before visual tuning.

## 9. Success criteria

- Source audit: ≤6 font sizes and ≤3 radii reachable from screens
  (roles/tokens only); banned-raw-size test green.
- Home first screen (390×844): hero photo, headline on one line, search,
  best-spot chip, and light-card top edge all visible.
- Goldens for 8 screens × 2 modes exist and have been eyeballed.
- Exactly one accent-filled surface per screen in goldens review.
- Analyze + tests green; DESIGN.md/AGENTS.md/PLAN.md/TODO.md updated.
