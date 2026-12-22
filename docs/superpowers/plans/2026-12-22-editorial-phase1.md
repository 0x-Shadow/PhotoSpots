# Editorial Atlas Phase 1 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Enforce one type scale, three radii, one accent signal, one motion system, and a 42%-height photo hero — with goldens for 8 screens in both modes.

**Architecture:** Phase 1 of 2 (spec §4) — tokens and hierarchy only; palette/fonts/accent colour unchanged (`#F4F6FB`/`#0B0F17`, `#2865E3`/`#4C8DFF`, Inter everywhere). Phase 2 (warm palette + Fraunces display font, spec §5) is a separate follow-up plan written after Phase 1 goldens are reviewed; it is cheap precisely because Phase 1 makes every screen role/token-driven.

**Tech Stack:** Flutter 3.47 / Dart 3.13, `provider`, existing test harness (`test/helpers/test_harness.dart`), goldens via `PHOTOSPOT_GOLDENS=1`.

**Spec:** `docs/superpowers/specs/2026-12-22-editorial-atlas-design.md`

## Global Constraints

- Type roles after this plan (spec §4.1): display 40/1.05 −1.2 w700; screenTitle 28/1.15 −0.8 w700; section 17/1.3 w600; body 15/1.5 w400; caption 12.5/1.4 w400; label 13/1.3 w600. Weights only 400/600/700.
- Radii after this plan (spec §4.2): card 20, control 14, pill 999 only.
- Hero: `0.42 × screen height`, clamp 320–420; black scrim only (0.32 bottom → transparent 60%, 0.18 top), both modes.
- One accent surface per screen: selected chips/nav use ink (`action`/`onAction`), accent reserved for the add action and text links.
- Motion: delete `AppPageTransitionsBuilder`; `AppMotion.slideUp` (220ms) / `slideUpModal` (340ms) + `PressButton` scale 0.97 are the only system; reduced motion via existing `durationOf`.
- No data/backend/feature changes; no new dependencies; no new screens.
- Every visual task: `flutter analyze` clean, `flutter test` green, goldens eyeballed (not blanket-accepted).

## Review Focus

- Hero at minimum clamp (320px) and on short screens: headline, spot chip and search must not overlap the nav capsule or each other — Task 4 golden + layout test at 390×844 and 360×640.
- Dark-mode selected chip: ink fill `#202836` with `onAction` text must stay ≥4.5:1 (it replaces the brighter accentSoft) — Task 4 contrast assertion.
- Raw-size scan false positives: `lib/widgets/map_pin.dart` pin labels and generated code must be migrated or explicitly allowlisted with a reason, never silently skipped — Task 2.
- Golden flake: font/version sensitivity already noted in `test/main_screens_golden_test.dart:19` (`--dart-define=APP_VERSION=1.0.0`); regenerate and compare per-screen, never `--update-goldens` blind — Task 8.
- Reduced motion after deleting the instant builder: `slideUp` routes must still honour `MediaQuery.disableAnimations` — Task 5 test.

---

### Task 1: Type roles and radius tokens in the theme

**Files:**
- Modify: `lib/theme/app_theme.dart` (`_textTheme` 384-453, `AppRadius` 457-465, dialog/sheet radii 334-347)
- Modify: `lib/theme/app_typography.dart`
- Test: `test/design_system_test.dart:94-115` (headline size), `:123-136` (rim test unaffected)

**Interfaces:**
- Consumes: nothing.
- Produces: `AppTypography.display/headline/title/body/caption/label(BuildContext)` returning the six spec roles (`headline` keeps its name, now 28pt — screenTitle; `title` now 17/600 — section). `AppRadius.card = 20`, `AppRadius.control = 14`, `AppRadius.pill = 999` as the only new names Tasks 2–3 migrate to; existing `sm/md/lg/xl` stay as aliases (`lg`/`xl` → 20, `md`/`sm` → 14/12) until Task 3 deletes them.

- [ ] **Step 1: Update the failing assertions** in `design_system_test.dart`: `headline.fontSize` 32 → 28; add role assertions — display 40/w700, title 17/w600, body 15, caption 12.5, label 13/w600.
- [ ] **Step 2: Run** `flutter test test/design_system_test.dart` — Expected: FAIL on size assertions.
- [ ] **Step 3: Implement** the `_textTheme` values from Global Constraints verbatim; set dialog/sheet/snackbar radii to `AppRadius.card`; add `card`/`control` constants to `AppRadius` (aliases unchanged this task).
- [ ] **Step 4: Run** `flutter test test/design_system_test.dart && flutter analyze` — Expected: PASS (other tests may fail on golden sizes only under `PHOTOSPOT_GOLDENS=1`; plain `flutter test` skips goldens).
- [ ] **Step 5: Commit** — `git commit -m "feat(theme): six-role type scale and card/control radii"`

### Task 2: Banned-raw-size scan test

**Files:**
- Create/Modify: `test/design_system_test.dart` (new group `raw design values are banned in screens and widgets`)

**Interfaces:**
- Consumes: role/token names from Task 1.
- Produces: `scan finds no fontSize/BorderRadius.circular(<digit>)/FontWeight.w500|w800|w900 in lib/screens or lib/widgets` — the gate Tasks 3 and 6 drive to zero. Allowlist: `lib/theme/**` excluded by construction; any other exclusion needs a comment with reason in the test.

- [ ] **Step 1: Write the scan test** — read all `lib/screens/*.dart` + `lib/widgets/*.dart` via `dart:io`, regex `fontSize:\s*[0-9]`, `BorderRadius\.circular\(\s*[0-9]`, `FontWeight\.w(500|800|900)`. Today it must list ~30 files (fontSize) — that list is the expected failure output.
- [ ] **Step 2: Run** `flutter test test/design_system_test.dart` — Expected: FAIL listing offending files.
- [ ] **Step 3: No implementation yet** (Tasks 3/6 fix). Confirm the failure list matches the audit counts (e.g. `spot_detail_screen.dart` 14 fontSize, `submit_screen.dart` 14).
- [ ] **Step 4: Commit the red test** — `git commit -m "test(design): ban raw font sizes, radii and extra weights in screens/widgets"`

### Task 3: Migrate widgets to roles/tokens

**Files:**
- Modify: `lib/widgets/ui_kit.dart`, `spot_row.dart`, `light_card.dart`, `place_card.dart`, `glass.dart`, `settings_tiles.dart`, `comments_section.dart`, `state_views.dart`, `saved_row.dart`, `map_pin.dart`, `sun_path.dart`, `photo_360_viewer.dart`, `framing_guide.dart`, `location_prompt.dart`, `moderation_dialogs.dart`, `update_sheet.dart`, `spot_details_form.dart`, `edit_profile_sheet.dart`, `edit_spot_sheet.dart`, `spot_image.dart`, `spot_mini_map.dart`
- Modify: `lib/theme/app_theme.dart` (delete `AppRadius.sm/md/lg/xl` once unused — grep proves it)

**Interfaces:**
- Consumes: `AppTypography` roles + `AppRadius.card/control/pill` (Task 1).
- Produces: role-driven shared widgets; `SpotRow`/`TodayLightCard` become the reference implementations later screens copy. Light-card countdown (`light_card.dart:166`, currently 20/w800) → `section` role with `copyWith(fontWeight: w700)` (a role override, not a raw size).

- [ ] **Step 1: Run the scan test** — Expected: FAIL (widgets listed).
- [ ] **Step 2: Migrate widget by widget**, mapping each raw size to the nearest Global-Constraint role (spec §4.1 table) and each radius to card/control/pill. `map_pin.dart` label → `caption` role (no allowlist).
- [ ] **Step 3: Run** `flutter test test/design_system_test.dart test/widget_test.dart test/light_engine_test.dart && flutter analyze` — Expected: PASS except remaining screen files in scan (still red overall — record count).
- [ ] **Step 4: Commit** — `git commit -m "refactor(widgets): drive shared widgets from type roles and radius tokens"`

### Task 4: Hero, nav, chips, topics

**Files:**
- Modify: `lib/screens/home_screen.dart` (hero 163-273, `_SpotStrip` 320-403, `_Topics` 405-448)
- Modify: `lib/screens/root_shell.dart` (`_NavBar` 210-246, `_AddNavItem` 248-266, `_NavItem` 268-327)
- Modify: `lib/screens/saved_screen.dart` (sort chips), any other chip row using accent fill (grep `accentSoft` fills)
- Test: `test/design_system_test.dart` (contrast), `test/flows_smoke_test.dart`, goldens home/saved

**Interfaces:**
- Consumes: migrated `SpotRow`/`TodayLightCard` (Task 3); `action`/`onAction` tokens.
- Produces: `_Hero` height `(MediaQuery.sizeOf(context).height * 0.42).clamp(320.0, 420.0)`; `_SpotStrip` as glass overlay chip on hero bottom edge (photo visible behind, `GlassPanel` flat/subtle); selected-chip style = `action` fill + `onAction` text (one shared `AppPill`-adjacent style in `ui_kit.dart` if duplicated); nav add = 46px circle, `BorderRadius.circular(AppRadius.pill)`; `_NavItem` selected = accent icon+label only, no pill background; topic icons `AppColors.textSecondary`.

- [ ] **Step 1: Write failing assertions** — (a) contrast: `action` vs `onAction` ≥ 4.5 in both modes (add to `design_system_test.dart`, mirroring the existing `ratio` helper at line 62); (b) layout: pump Home at 390×844 via existing harness, expect `finder` for the TodayLightCard text (`Sunrise`) to be in the viewport (`tester.getTopLeft(...).dy < 844`).
- [ ] **Step 2: Run** the new tests — Expected: FAIL (hero still 520–900 clamp; no chip contrast test yet).
- [ ] **Step 3: Implement** hero/nav/chip/topic changes per Interfaces; hero copy colour = white on scrim (photo-scrim exception already in AGENTS.md rule 1), headline box width removed (max 300).
- [ ] **Step 4: Run** `flutter test test/design_system_test.dart test/flows_smoke_test.dart test/nav_bar_test.dart && flutter analyze` — Expected: PASS. Then `PHOTOSPOT_GOLDENS=1 flutter test test/main_screens_golden_test.dart --dart-define=APP_VERSION=1.0.0 --update-goldens`, **open** `light-home.png`/`dark-home.png`/`light-saved.png` and verify: one-line headline, light-card edge visible, single accent surface. Re-run without `--update-goldens` to confirm green.
- [ ] **Step 5: Commit** — `git commit -m "feat(home): 42% photo hero, ink chips, circular add action"`

### Task 5: One motion system

**Files:**
- Modify: `lib/theme/app_theme.dart` (delete `pageTransitionsTheme` builders 370-379 and `AppPageTransitionsBuilder` 575-588)
- Modify: `lib/theme/app_animations.dart` only if references break (none expected — `slideUp` is self-contained)
- Test: `test/design_system_test.dart:81-92`

**Interfaces:**
- Consumes: `AppMotion.slideUp/slideUpModal` (unchanged).
- Produces: `AppTheme.light.pageTransitionsTheme.builders` contains no `AppPageTransitionsBuilder` (platform defaults).

- [ ] **Step 1: Rewrite the test** at `design_system_test.dart:81`: expect `builders[platform]` isNot `AppPageTransitionsBuilder` for all platforms; add reduced-motion guard: `AppMotion.durationOf` with `disableAnimations: true` returns `Duration.zero` (widget test with `MediaQuery(disableAnimations: true)`).
- [ ] **Step 2: Run** — Expected: FAIL (builder still installed).
- [ ] **Step 3: Delete** the `pageTransitionsTheme` override and the `AppPageTransitionsBuilder` class; grep `AppPageTransitionsBuilder` → zero hits in `lib/` and `test/`.
- [ ] **Step 4: Run** `flutter test && flutter analyze` — Expected: PASS.
- [ ] **Step 5: Commit** — `git commit -m "refactor(motion): slideUp is the only transition system"`

### Task 6: Migrate remaining screens (scan to zero)

**Files:**
- Modify: all remaining `lib/screens/*.dart` flagged by the scan (`map_screen`, `spot_detail_screen`, `submit_screen`, `search_screen`, `auth_screen`, `onboarding_screen`, `settings_screen`, `settings_pages`, `profile_screen`, `author_profile_screen`, `categories_screen`, `plan_trip_screen`, `photo_preview_screen`, `splash_screen`, `saved_screen`, `spot_list_screen`, `legal_screen`, `library_screen`, `home_screen` leftovers)

**Interfaces:**
- Consumes: roles/tokens (Tasks 1, 3), hero/nav patterns (Task 4).
- Produces: scan test fully green; no `fontSize:`/raw radius/extra weights outside `lib/theme/`.

- [ ] **Step 1: Run scan test** — Expected: FAIL listing remaining screens.
- [ ] **Step 2: Migrate screen by screen** (spot_detail and submit first — largest counts, 14 each). Map-pin label sizes in `map_screen.dart` → `caption`/`label` roles.
- [ ] **Step 3: Run** `flutter test && flutter analyze` — Expected: PASS, scan green.
- [ ] **Step 4: Commit** — `git commit -m "refactor(screens): migrate all screens to type roles and radius tokens"`

### Task 7: Thin states — Saved prompt, Profile saves strip

**Files:**
- Modify: `lib/screens/saved_screen.dart` (prompt card when 1–2 saves), `lib/screens/profile_screen.dart` ("Your saves" strip)
- Test: `test/flows_smoke_test.dart` or new cases in `test/spot_library_test.dart` style

**Interfaces:**
- Consumes: `AppCard`, `SpotImage`, `RootShell.openTab`.
- Produces: Saved shows quiet `AppCard` "Find more spots" → Map tab only when `1 <= savedCount < 3` (never in the zero-item empty state); Profile "Your saves" = horizontal `ListView` of up to 8 saves, thumb 64px radius `control`, 44pt+ targets with semantics labels.

- [ ] **Step 1: Write failing tests** — pump Saved with 2 saved fixtures: find "Find more spots"; pump with 3: absent; pump with 0: existing empty state, prompt absent. Pump Profile with ≥2 saves: strip renders 2+ thumbnails, tap opens spot.
- [ ] **Step 2: Run** — Expected: FAIL (prompt/strip absent).
- [ ] **Step 3: Implement** per Interfaces.
- [ ] **Step 4: Run** `flutter test && flutter analyze` + goldens eyeball for saved/profile — Expected: PASS.
- [ ] **Step 5: Commit** — `git commit -m "feat(saved/profile): next-action prompt and saves strip"`

### Task 8: Golden coverage 8 screens × 2 modes + docs

**Files:**
- Modify: `test/main_screens_golden_test.dart` (add `map`, `detail`, `search`, `submit` entries — reuse `_FixtureRepository`)
- Modify: `docs/DESIGN.md` (type/radius tables), `AGENTS.md` (design rules that changed), `PLAN.md`, `TODO.md` (checklist per AGENTS.md contract)
- Create: `test/goldens/{light,dark}-{map,detail,search,submit}.png`

**Interfaces:**
- Consumes: everything above.
- Produces: 16 goldens; updated docs matching shipped tokens.

- [ ] **Step 1: Extend the golden entry map** (lines 62-67) with the four new screens. Map risk: `flutter_map` tiles need network — pump with the fixture repo, wait 200ms as existing entries do, capture whatever renders (canvas background + pins acceptable); if tile loading makes the golden nondeterministic, exclude `map` with a comment in the test and record the reason in `TODO.md` instead of shipping a flaky golden.
- [ ] **Step 2: Generate and eyeball all 16**: `PHOTOSPOT_GOLDENS=1 flutter test test/main_screens_golden_test.dart --dart-define=APP_VERSION=1.0.0 --update-goldens`, open every PNG, check one-accent-per-screen and no overflow; fix, don't accept blindly.
- [ ] **Step 3: Run** without `--update-goldens` + full `flutter test && flutter analyze` — Expected: PASS.
- [ ] **Step 4: Update docs** — DESIGN.md tables to shipped values, AGENTS.md rule edits if any, PLAN.md status, TODO.md checkboxes (golden coverage item).
- [ ] **Step 5: Commit** — `git commit -m "test(goldens): cover 8 main screens in both modes; update design docs"`

## Phase 2 gate

Write `docs/superpowers/plans/<date>-editorial-phase2.md` only after Task 8 goldens are reviewed: warm palette tokens (spec §5.1, AA-verified pairs: faint/paper 5.19:1, accent/paper 6.61:1, dark accent/ink 8.30:1), Fraunces bundling with OFL licence (palette-only fallback §5.2), optional full-bleed `SpotRow` experiment (§5.3, adopt-or-revert on goldens).
